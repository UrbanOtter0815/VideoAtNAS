#!/usr/bin/env python3
"""Only needed to regenerate assets; build uses the included PNG files."""
from pathlib import Path
from PIL import Image, ImageOps, ImageFilter, ImageDraw
import json, shutil
root = Path(__file__).resolve().parents[1]
assets = root/'Resources'/'Assets.xcassets'
def content(path, data):
 path.mkdir(parents=True, exist_ok=True)
 (path/'Contents.json').write_text(json.dumps({'info': {'author':'xcode','version':1}, **data}, indent=2))
content(assets,{})
master = Image.open(root/'Design'/'AppIcon-master.png').convert('RGB')
brand = assets/'App Icon & Top Shelf Image.brandassets'
entries=[]
for name,size,scales in [('App Icon - Small',(400,240),[1,2]),('App Icon - Large',(1280,768),[1])]:
 stack=brand/(name+'.imagestack')
 content(stack,{'layers':[{'filename':'Foreground.imagestacklayer'},{'filename':'Background.imagestacklayer'}]})
 for layer in ['Foreground','Background']:
  layerpath=stack/(layer+'.imagestacklayer')
  content(layerpath, {})
  imagepath=layerpath/'Content.imageset'
  images=[]
  for scale in scales:
   dims=tuple(d*scale for d in size)
   img=ImageOps.fit(master,dims,method=Image.Resampling.LANCZOS)
   # Keep the approved artwork intact. A transparent front layer avoids
   # duplicating or clipping the NAS silhouette when tvOS applies parallax.
   if layer=='Foreground': img=Image.new('RGBA',dims,(0,0,0,0))
   imagepath.mkdir(parents=True,exist_ok=True)
   filename=f'{layer}-{scale}x.png'; img.save(imagepath/filename)
   images.append({'idiom':'tv','filename':filename,'scale':f'{scale}x'})
  content(imagepath,{'images':images})
 entries.append({'idiom':'tv','filename':stack.name,'role':'primary-app-icon','size':f'{size[0]}x{size[1]}'})
for name,size,role in [('Top Shelf Image',(1920,720),'top-shelf-image'),('Top Shelf Image Wide',(2320,720),'top-shelf-image-wide')]:
 path=brand/(name+'.imageset'); images=[]
 for scale in [1,2]:
  dims=tuple(d*scale for d in size)
  shelf=Image.open(root/'Design'/'TopShelf-Filmarchiv.png').convert('RGB')
  # Fit the whole composition without cropping its title/tagline at either ratio.
  backdrop=Image.new('RGB',dims,(5,14,25))
  artwork=ImageOps.contain(shelf,dims,method=Image.Resampling.LANCZOS)
  backdrop.paste(artwork,((dims[0]-artwork.width)//2,(dims[1]-artwork.height)//2))
  path.mkdir(parents=True,exist_ok=True); filename=f'TopShelf-{scale}x.png'; backdrop.save(path/filename)
  images.append({'idiom':'tv','filename':filename,'scale':f'{scale}x'})
 content(path,{'images':images})
 entries.append({'idiom':'tv','filename':path.name,'role':role,'size':f'{size[0]}x{size[1]}'})
content(brand,{'assets':entries})
path=assets/'BrandMark.imageset'; content(path,{'images':[{'idiom':'universal','filename':'BrandMark.png'}]})
ImageOps.fit(master,(800,480),method=Image.Resampling.LANCZOS).save(path/'BrandMark.png')
path=assets/'TMDBLogo.imageset'; content(path,{'images':[{'idiom':'universal','filename':'TMDB.svg'}],'properties':{'preserves-vector-representation':True}})
shutil.copyfile(root/'Design'/'TMDB.svg',path/'TMDB.svg')
print('Layered tvOS icons, Top Shelf and in-app branding generated.')
