// Original clockwork minimap parts, in UI units. Movable parts use padded
// UVs like the compass. Their local positive y axis points away from the dot.
const fs=require('node:fs'),path=require('node:path')
const ink=0x331807, highlight=0xffedab, gold=0xe4a637, amber=0xb56b14
function ring(x,y){
  const u=Math.abs(x),r=Math.hypot(x,y)
  if(r<9.2||r>13.2||u<5.5+.28*(12-Math.abs(y)))return
  if(r<10.3||r>12.35||u<6.25+.28*(12-Math.abs(y)))return ink
  if(Math.hypot(u-11.3,y)<.85)return highlight
  if(r>11.6)return y>-2?highlight:gold
  return y>4?gold:amber
}
function facet(y,points){
  for(let i=1;i<points.length;i++){
    const [a,b]=points[i-1],[c,d]=points[i]
    if(y>=a&&y<=c)return b+(d-b)*(y-a)/(c-a)
  }
  return -1
}
const shapes={
  ClockShort:[[-6.5,.2],[2.9,4.4],[6.5,2.6]],
  ClockStem:[[-7,3.6],[-3,1.65],[7,1.5]],
  ClockTip:[[-7,.4],[-3.2,3.9],[6.5,.2]]
}
function hand(name,x,y){
  const w=facet(y,shapes[name]),u=Math.abs(x)
  if(u>w)return
  if(u>w-.77||y>6||y< -6.5)return ink
  if(name==='ClockShort'&&y<1.3+.43*u)return x<0?0xfffce2:0xbcc0b6
  if(name==='ClockTip'&&Math.abs(y+3.1)+1.4*u<2)return 0x6c3810
  return x<0?(u<.55?0xffdf72:highlight):(u<1?gold:amber)
}
module.exports=function writeClockArt(dir){
  for(const name of ['ClockRing',...Object.keys(shapes)]){
    const fixed=name==='ClockRing', size=fixed?64:128
    const data=Buffer.alloc(18+4*size*size)
    data[2]=2;data.writeUInt16LE(size,12);data.writeUInt16LE(size,14)
    data[16]=32;data[17]=0x28
    for(let j=0;j<size;j++)for(let i=0;i<size;i++){
      let b=0,g=0,r=0,n=0
      for(let k=0;k<16;k++){
        const x=(i+(k%4+.5)/4-size/2)/2,y=(size/2-j-(Math.floor(k/4)+.5)/4)/2
        const color=fixed?ring(x,y):hand(name,x,y)
        if(color===undefined)continue
        b+=color&255;g+=color>>8&255;r+=color>>16;n++
      }
      if(n)data.set([Math.round(b/n),Math.round(g/n),Math.round(r/n),Math.round(n*255/16)],18+4*(j*size+i))
    }
    fs.writeFileSync(path.join(dir,name+'.tga'),data)
  }
}
