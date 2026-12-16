// Export the approved vector at build time. The client loads a single RGBA texture.
const fs=require('node:fs'),path=require('node:path'),sharp=require('sharp')
module.exports=async function exportBullseye(dir){
  const size=64
  const rgba=await sharp(path.join(__dirname,'Bullseye.svg'),{density:288})
    .resize(size,size).ensureAlpha().raw().toBuffer()
  const tga=Buffer.alloc(18+size*size*4)
  tga[2]=2
  tga.writeUInt16LE(size,12)
  tga.writeUInt16LE(size,14)
  tga[16]=32
  tga[17]=0x28
  for(let i=0;i<rgba.length;i+=4){
    tga.set([rgba[i+2],rgba[i+1],rgba[i],rgba[i+3]],18+i)
  }
  fs.writeFileSync(path.join(dir,'Bullseye.tga'),tga)
}
