// Original flared metal route marks. Pixel centres use the mock's UI units.
const fs=require('node:fs'),path=require('node:path')
module.exports=function writeRouteArt(dir){
  for(const silver of [false,true]){
    const [ink,low,mid,high]=silver?[0x1c2330,0x5c6977,0xbcced8,0xf4ffff]:[0x361a09,0x93460d,0xeeb144,0xfff4ae]
    const parts={
      Peg(x,y){
        y+=4.9
        const u=Math.abs(x),v=Math.abs(y-7)
        if(v<3.55&&u<3.55&&v+.52*u<3.55){
          if(v>2.4||u>2.42||v+.52*u>2.45)return ink
          return y>7.4||x<-.7&&y>6.5?high:y<6.6?low:mid
        }
        const w=2+3*Math.max(0,Math.min(1,(3.5-y)/2))**2
        if(y>5||y<-.8+.12*u||u>w)return
        if(y<.25+.12*u||u>w-.95)return ink
        return x<-.55?high:x>.55?low:mid
      },
      Tip(x,y){
        const u=Math.abs(x),w=1.8*(y< -3.2?.4+3.5*(y+7)/3.8:3.9-3.7*(y+3.2)/9.7)
        if(y< -7||y>6.5||u>w)return
        if(u>w-1.15||y< -5.9||y>5.7)return ink
        if(Math.abs(y+3)+u*.8<2)return low
        return x<-.5?high:x>.5?low:mid
      },
      Dot(x,y){
        const d=Math.hypot(x,y)
        if(d<2.15)return d>1.48?ink:silver?0xe4f1ff:0xffdc65
      }
    }
    for(const [kind,paint] of Object.entries(parts)){
      const size=kind==='Dot'?16:64,span=kind==='Dot'?5:kind==='Tip'?64:16
      const data=Buffer.alloc(18+4*size*size)
      data[2]=2;data.writeUInt16LE(size,12);data.writeUInt16LE(size,14)
      data[16]=32;data[17]=0x28
      for(let j=0;j<size;j++)for(let i=0;i<size;i++){
        let b=0,g=0,r=0,n=0
        for(let k=0;k<16;k++){
          const color=paint(((i+(k%4+.5)/4)/size-.5)*span,(.5-(j+(Math.floor(k/4)+.5)/4)/size)*span)
          if(color===undefined)continue
          b+=color&255;g+=color>>8&255;r+=color>>16;n++
        }
        if(n)data.set([Math.round(b/n),Math.round(g/n),Math.round(r/n),Math.round(n*255/16)],18+4*(j*size+i))
      }
      fs.writeFileSync(path.join(dir,'Route'+(silver?'Silver':'Gold')+kind+'.tga'),data)
    }
  }
}
