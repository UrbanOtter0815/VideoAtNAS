import Foundation
import KSPlayer

/// FFmpeg calls AVIO on its reader thread. Only the byte copy is synchronous;
/// SMB work runs on Swift's executor, never on the UI thread. Credentials stay
/// inside NASClient, not in URLs, player options or FFmpeg logs.
final class SMBAVIO: AbstractAVIOContext, @unchecked Sendable {
    private let video: Video
    private let client: NASClient
    private let lock = NSLock()
    private var stopped = false
    private var pending: ByteRead?
    // FFmpeg serializes reads/seeks for this AVIO context.
    private var offset: Int64 = 0
    private var cache = Data()
    private var cacheStart: Int64 = 0
    private var readCache: PlaybackReadCache

    init(video: Video, client: NASClient, preview: Bool = false) {
        self.video = video; self.client = client
        readCache = PlaybackReadCache(byteLimit: preview ? 8 * 1_024 * 1_024 : 0)
        super.init(bufferSize: 32 * 1024)
    }
    override func fileSize() -> Int64 { video.size }
    override func read(buffer: UnsafePointer<UInt8>?, size: Int32) -> Int32 {
        guard !Thread.isMainThread, let buffer, size > 0 else { return -5 }
        lock.lock(); let cancelled = stopped; lock.unlock()
        guard !cancelled else { return -1414092869 } // AVERROR_EXIT
        guard offset < video.size else { return -541478725 } // AVERROR_EOF
        if cache.isEmpty || offset < cacheStart || offset >= cacheStart + Int64(cache.count) {
            let blockStart = readCache.byteLimit > 0 ? offset - offset % 262_144 : offset
            if let data = readCache.data(at: blockStart) {
                cache = data; cacheStart = blockStart
            } else {
                let request = ByteRead()
                lock.lock()
                guard !stopped else { lock.unlock(); return -1414092869 }
                pending = request
                lock.unlock()
                let start = blockStart
                let end = start + min(262_144, video.size - start)
                let task = Task.detached { [client, video] in
                    do { request.finish(.success(try await client.previewBytes(video, range: start..<end))) }
                    catch { request.finish(.failure(error)) }
                }
                request.attach(task)
                // NAS timeout is 30 s; shutdown signals this wait immediately.
                let result = request.wait(seconds: 35)
                lock.lock(); pending = nil; let closed = stopped; lock.unlock()
                guard !closed else { return -1414092869 }
                guard case .success(let data) = result, !data.isEmpty else { return -5 }
                cache = data; cacheStart = start
                readCache.insert(data, at: start)
            }
        }
        let index = Int(offset - cacheStart)
        let count = min(Int(size), cache.count - index)
        cache.withUnsafeBytes { bytes in
            UnsafeMutablePointer(mutating: buffer).update(from: bytes.baseAddress!.assumingMemoryBound(to: UInt8.self).advanced(by: index), count: count)
        }
        offset += Int64(count)
        return Int32(count)
    }
    override func seek(offset delta: Int64, whence: Int32) -> Int64 {
        lock.lock(); let cancelled = stopped; lock.unlock()
        guard !cancelled else { return -1414092869 }
        guard let target = PlaybackBytePosition.seek(current: offset, size: video.size, offset: delta, whence: whence) else { return -22 }
        offset = target
        return target
    }
    override func close() {
        lock.lock(); stopped = true; let request = pending; pending = nil; lock.unlock()
        request?.cancel()
    }
    deinit { close() }
}

private final class ByteRead: @unchecked Sendable {
    private let lock = NSLock()
    private let signal = DispatchSemaphore(value: 0)
    private var result: Result<Data, Error>?
    private var task: Task<Void, Never>?
    func attach(_ new: Task<Void, Never>) {
        lock.lock()
        if result != nil { lock.unlock(); new.cancel(); return }
        task = new; lock.unlock()
    }
    func finish(_ value: Result<Data, Error>) {
        lock.lock()
        guard result == nil else { lock.unlock(); return }
        result = value; task = nil; lock.unlock(); signal.signal()
    }
    func cancel() {
        lock.lock(); let work = task; task = nil; lock.unlock()
        work?.cancel(); finish(.failure(CancellationError()))
    }
    func wait(seconds: Double) -> Result<Data, Error> {
        if signal.wait(timeout: .now() + seconds) == .timedOut { cancel() }
        lock.lock(); defer { lock.unlock() }
        return result ?? .failure(CancellationError())
    }
}

final class NASFFmpegOptions: KSOptions {
    let io: SMBAVIO
    init(video: Video, client: NASClient, preview: Bool = false) {
        io = SMBAVIO(video: video, client: client, preview: preview)
        super.init()
        isAccurateSeek = false
        isSeekedAutoPlay = false
        preferredForwardBufferDuration = 3
        maxBufferDuration = 15
        registerRemoteControll = false
    }
    override func process(url: URL) -> AbstractAVIOContext? { io }
}
