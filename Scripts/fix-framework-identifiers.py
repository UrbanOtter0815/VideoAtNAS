#!/usr/bin/env python3
"""Normalize malformed upstream FFmpeg bundle IDs in the built app only.

Run after embedding, before the app signature. Never edit package checkouts.
Framework names, executables, install names and module names are unchanged.
"""
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys

VALID_ID = re.compile(r'[A-Za-z0-9.-]+', re.ASCII)


def fixed_identifier(value):
    if not isinstance(value, str) or not value:
        raise ValueError('Missing CFBundleIdentifier')
    if VALID_ID.fullmatch(value):
        return value
    # Only known upstream FFmpeg identifiers are eligible for correction.
    if value.startswith('com.kintan.ksplayer.'):
        corrected = value.replace('_', '-')
        if VALID_ID.fullmatch(corrected):
            return corrected
    raise ValueError(f'Unexpected invalid framework CFBundleIdentifier: {value!r}')


def normalize(frameworks, env, run=subprocess.run):
    if not frameworks.is_dir():
        raise ValueError(f'Embedded Frameworks directory is missing: {frameworks}')
    entries = []
    identifiers = set()
    for framework in sorted(frameworks.glob('*.framework')):
        plist = framework / 'Info.plist'
        with plist.open('rb') as handle:
            data = plistlib.load(handle)
        old = data.get('CFBundleIdentifier')
        new = fixed_identifier(old)
        if new in identifiers:
            raise ValueError(f'Duplicate embedded framework identifier: {new}')
        identifiers.add(new)
        entries.append((framework, plist, data, old, new))
    signing = env.get('CODE_SIGNING_ALLOWED', 'YES') != 'NO'
    identity = env.get('EXPANDED_CODE_SIGN_IDENTITY', '').strip()
    if signing and not identity:
        if env.get('PLATFORM_NAME') == 'appletvsimulator':
            identity = '-'
        elif any(old != new for _, _, _, old, new in entries):
            raise ValueError('Missing signing identity for corrected device frameworks')
    for framework, plist, data, old, new in entries:
        if old == new:
            continue
        data['CFBundleIdentifier'] = new
        with plist.open('wb') as handle:
            plistlib.dump(data, handle, fmt=plistlib.FMT_BINARY, sort_keys=False)
        if signing:
            # Do not preserve the old identifier in the replacement signature.
            command = ['/usr/bin/codesign', '--force', '--sign', identity,
                       '--timestamp=none', '--identifier', new]
            keychain = env.get('OTHER_CODE_SIGN_FLAGS', '')
            if keychain:
                import shlex
                command += shlex.split(keychain)
            run(command + [str(framework)], check=True)
            run(['/usr/bin/codesign', '--verify', '--strict', str(framework)], check=True)
        else:
            # Unsigned command-line builds must not retain a now-invalid signature.
            if (framework / '_CodeSignature').exists():
                run(['/usr/bin/codesign', '--remove-signature', str(framework)], check=True)
        print(f'Corrected {framework.name}: {old} -> {new}', flush=True)
    print(f'Validated {len(entries)} embedded framework identifiers.', flush=True)


if __name__ == '__main__':
    try:
        env = dict(os.environ)
        path = Path(env['TARGET_BUILD_DIR']) / env['FRAMEWORKS_FOLDER_PATH']
        normalize(path, env)
    except Exception as exc:
        print(f'error: Framework identifier validation failed: {exc}', file=sys.stderr)
        sys.exit(1)
