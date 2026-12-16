// Rasterise the original leather study once. No per-frame drawing in Lua.
const fs = require('node:fs'), path = require('node:path'), sharp = require('sharp')
const read = name => fs.readFileSync(path.join(__dirname,name+'.svg'),'utf8')
// 25 progress steps on one texture. Inset the icon so corners clear the rim.
function rings(){
  let s='<svg xmlns="http://www.w3.org/2000/svg" width="512" height="256">'
  for(let i=0;i<=24;i++){
    s+='<g transform="translate('+(i%8*64+32)+' '+(Math.floor(i/8)*64+32)+')">'+
      '<circle r="30" fill="#241308" stroke="#0d0804" stroke-width="3"/>'+
      '<circle r="27" fill="none" stroke="#794828" stroke-width="6"/>'+
      '<circle r="30" fill="none" stroke="#e6bc76" stroke-width="1.5"/>'
    if(i) s+='<circle r="27" transform="rotate(-90)" fill="none" stroke="'+(i===24?'#fdf5d3':'#ffbf44')+
      '" stroke-width="5" stroke-dasharray="'+(i*54*Math.PI/24)+' 200"/>'
    s+='</g>'
  }
  return s+'</svg>'
}
async function write(dir,name,svg){
  const {data,info:{width,height}}=await sharp(Buffer.from(svg)).ensureAlpha().raw().toBuffer({resolveWithObject:true})
  if(name==='WornHide'){
    // Top half is a stitched strip fading out along its lower edge.
    // Bottom half is a neutral wash for individual labels, with clear ends.
    const ramp=x=>{const t=Math.max(0,Math.min(1,x));return t*t*(3-2*t)}
    for(let y=0;y<height;y++)for(let x=0;x<width;x++){
      const i=4*(y*width+x), side=Math.min(x,width-1-x)/width
      if(y<height/2){
        data[i+3]*=ramp(side/.23)*ramp((height/2-1-y)/38)
      }else{
        data[i]=19;data[i+1]=20;data[i+2]=20
        data[i+3]=255*ramp(side/.16)*ramp(Math.min(y-height/2,height-1-y)/17)
      }
    }
  }
  const out=Buffer.alloc(18+data.length)
  out[2]=2;out.writeUInt16LE(width,12);out.writeUInt16LE(height,14);out[16]=32;out[17]=0x28
  for(let i=0;i<data.length;i+=4)out.set([data[i+2],data[i+1],data[i],data[i+3]],18+i)
  fs.writeFileSync(path.join(dir,name+'.tga'),out)
}
module.exports=async dir=>{
  await write(dir,'WornHide',read('WornHide').replace('height="512"','height="128"')
    .replace('6 4 272 246','6 6 272 110'))
  await write(dir,'Bezel',read('Bezel'))
  await write(dir,'GoalRings',rings())
}
