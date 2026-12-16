// Bench-only, provider-independent spatial comparison. No WoW or DOM dependencies.
export const DEFAULT_OPTIONS=Object.freeze({method:'merge',cellSize:0.16,maxRadius:0.12,aspect:1.5,workPerYield:128,reassignImprovement:0.15});
const cmp=(a,b)=>a<b?-1:a>b?1:0;
const pointOrder=(a,b)=>a.x-b.x||a.y-b.y||cmp(a.id,b.id);
function options(input){
  const o={...DEFAULT_OPTIONS,...input};
  if(!['grid','merge','reassign'].includes(o.method))throw Error('Unknown grouping method');
  for(const k of ['cellSize','maxRadius','aspect'])if(!Number.isFinite(o[k])||o[k]<=0)throw Error(`Invalid ${k}`);
  if(!Number.isInteger(o.workPerYield)||o.workPerYield<1||o.workPerYield>4096)throw Error('Invalid workPerYield');
  if(!Number.isFinite(o.reassignImprovement)||o.reassignImprovement<0||o.reassignImprovement>=1)throw Error('Invalid reassignment improvement');
  return o;
}
const d2=(a,b,o)=>((a.x-b.x)*o.aspect)**2+(a.y-b.y)**2;
const box=(a,b)=>({minX:Math.min(a.minX,b.minX),maxX:Math.max(a.maxX,b.maxX),minY:Math.min(a.minY,b.minY),maxY:Math.max(a.maxY,b.maxY)});
const fits=(b,o)=>((b.maxX-b.minX)*o.aspect)**2+(b.maxY-b.minY)**2<=4*o.maxRadius**2+1e-15;
const position=g=>{g.x=(g.minX+g.maxX)/2;g.y=(g.minY+g.maxY)/2;};
const pointBox=p=>({minX:p.x,maxX:p.x,minY:p.y,maxY:p.y});
const cell=(p,o)=>({x:Math.floor(p.x/o.cellSize),y:Math.floor(p.y/o.cellSize)});
const key=c=>`${c.x},${c.y}`;

// Every yielded internal step has bounded arithmetic / one record or candidate visit.
// Stable bottom-up merge sorting avoids an uninterruptible Array.sort on dense input.
function* ordered(input,state){
  let a=[],b=[],ids=new Map();
  for(const p of input){
    if(!p||typeof p.id!=='string'||!Number.isFinite(p.x)||!Number.isFinite(p.y)||p.x<0||p.x>1||p.y<0||p.y>1)throw Error('Expected identified normalized point');
    const old=ids.get(p.id);if(old&&(old.x!==p.x||old.y!==p.y))throw Error('Conflicting coordinates for one record ID');
    ids.set(p.id,p);a.push(p);state.processed=a.length;yield state.phase='validate';
  }
  for(let width=1;width<a.length;width*=2){
    for(let start=0;start<a.length;start+=width*2){
      let i=start,j=Math.min(start+width,a.length),end=Math.min(start+2*width,a.length),leftEnd=j;
      for(let k=start;k<end;k++){
        b[k]=i<leftEnd&&(j>=end||pointOrder(a[i],a[j])<=0)?a[i++]:a[j++];yield state.phase='order';
      }
    }
    [a,b]=[b,a];
  }
  let unique=[],last;
  for(const p of a){
    // Exact coordinate dedup per resource; canonical smallest ID wins. No rounding.
    if(!last||last.x!==p.x||last.y!==p.y){unique.push(p);last=p;}else state.duplicates++;
    yield state.phase='deduplicate';
  }
  return unique;
}
function* work(input,o,state){
  const points=yield* ordered(input,state),groups=[],buckets=new Map(),owners=new Map();
  const activate=g=>{const k=key(cell(g,o));let s=buckets.get(k);if(!s)buckets.set(k,s=new Set());s.add(g);g.bucket=k;};
  const removeIndex=g=>{const s=buckets.get(g.bucket);if(s){s.delete(g);if(!s.size)buckets.delete(g.bucket);}};
  const reindex=g=>{removeIndex(g);activate(g);};
  const seedBuckets=new Map();
  for(const p of points){
    const k=key(cell(p,o));let candidates=seedBuckets.get(k);if(!candidates)seedBuckets.set(k,candidates=[]);
    let selected=null,score=Infinity;
    for(const g of candidates){
      const dist=d2(p,g,o);
      if((o.method==='grid'||fits(box(g,pointBox(p)),o))&&(dist<score||(dist===score&&cmp(g.id,selected?.id||'')<0))){selected=g;score=dist;}
      yield state.phase='bucket';
    }
    if(!selected){selected={id:p.id,...pointBox(p),x:p.x,y:p.y,count:0,head:null,tail:null,active:true};groups.push(selected);candidates.push(selected);}
    const n={point:p,prev:selected.tail,next:null,owner:selected};
    if(selected.tail)selected.tail.next=n;else selected.head=n;selected.tail=n;selected.count++;
    Object.assign(selected,box(selected,pointBox(p)));position(selected);owners.set(p.id,n);yield state.phase='bucket';
  }
  for(const g of groups){activate(g);yield state.phase='index';}
  function* neighbours(g){
    const c=cell(g,o),rx=Math.ceil(2*o.maxRadius/o.aspect/o.cellSize)+1,ry=Math.ceil(2*o.maxRadius/o.cellSize)+1;
    // Bounds clamp empty-cell scanning to the normalized map domain.
    const minX=Math.max(0,c.x-rx),maxX=Math.min(Math.floor(1/o.cellSize),c.x+rx);
    const minY=Math.max(0,c.y-ry),maxY=Math.min(Math.floor(1/o.cellSize),c.y+ry);
    // Tiny cells must not turn sparse data into a huge empty-grid scan.
    if((maxX-minX+1)*(maxY-minY+1)>buckets.size){
      for(const [k,set] of buckets){
        const [x,y]=k.split(',').map(Number);
        if(x>=minX&&x<=maxX&&y>=minY&&y<=maxY)for(const other of set)yield other;
        yield null;
      }
      return;
    }
    for(let y=minY;y<=maxY;y++){
      for(let x=minX;x<=maxX;x++){
        const set=buckets.get(`${x},${y}`);if(set)for(const other of set)yield other;
        yield null;
      }
    }
  }
  if(o.method!=='grid')for(const g of groups){
    if(!g.active){yield state.phase='merge';continue;}
    while(true){
      let target=null,best=Infinity;
      for(const other of neighbours(g)){
        if(other&&other!==g&&other.active&&fits(box(g,other),o)){
          const score=d2(g,other,o);
          if(score<best||(score===best&&cmp(other.id,target?.id||'')<0)){target=other;best=score;}
        }
        yield state.phase='merge';
      }
      if(!target)break;
      removeIndex(g);removeIndex(target);
      // Link membership in constant time; update owner references incrementally.
      for(let n=target.head;n;n=n.next){n.owner=g;yield state.phase='merge-members';}
      g.tail.next=target.head;target.head.prev=g.tail;g.tail=target.tail;g.count+=target.count;
      Object.assign(g,box(g,target));position(g);g.id=cmp(g.id,target.id)<0?g.id:target.id;
      target.active=false;target.head=target.tail=null;target.count=0;activate(g);yield state.phase='merge';
    }
  }
  if(o.method==='reassign')for(const p of points){
    const n=owners.get(p.id),source=n.owner,ownDistance=d2(p,source,o);
    let target=null,best=ownDistance*(1-o.reassignImprovement)**2;
    for(const other of neighbours({x:p.x,y:p.y})){
      if(other&&other.active&&other!==source&&fits(box(other,pointBox(p)),o)){
        const score=d2(p,other,o);
        if(score<best||(target&&score===best&&cmp(other.id,target.id)<0)){target=other;best=score;}
      }
      yield state.phase='reassign';
    }
    if(target){
      if(n.prev)n.prev.next=n.next;else source.head=n.next;
      if(n.next)n.next.prev=n.prev;else source.tail=n.prev;
      source.count--;if(!source.count){source.active=false;removeIndex(source);}
      n.prev=target.tail;n.next=null;n.owner=target;target.tail.next=n;target.tail=n;target.count++;
      Object.assign(target,box(target,pointBox(p)));position(target);reindex(target);
      // Keep donor's conservative bounds until final output. One pass prevents oscillation.
      yield state.phase='reassign';
    }
  }
  const output=[];
  for(const g of groups){
    if(!g.active){yield state.phase='finalize';continue;}
    let members=[],bounds=null;
    for(let n=g.head;n;n=n.next){members.push(n.point);bounds=bounds?box(bounds,pointBox(n.point)):pointBox(n.point);yield state.phase='finalize';}
    const center={x:(bounds.minX+bounds.maxX)/2,y:(bounds.minY+bounds.maxY)/2};let radius=0;
    for(const p of members){radius=Math.max(radius,Math.sqrt(d2(p,center,o)));yield state.phase='finalize';}
    const area=Math.PI*radius**2;
    output.push({id:g.id,...center,count:members.length,points:members,cell:cell(center,o),bounds,radius,area,density:area>0?members.length/area:null});
    yield state.phase='finalize';
  }
  state.total=points.length;state.clusters=output.length;
  return output;
}
export function* clusterSteps(points,inputOptions={}){
  const o=options(inputOptions),state={phase:'start',operations:0,processed:0,total:points.length,duplicates:0},worker=work(points,o,state);
  let chunk=0;
  while(true){
    const next=worker.next();
    if(next.done)return next.value;
    state.operations++;chunk++;
    if(chunk>=o.workPerYield){chunk=0;yield {...state};}
  }
}
export function runGrouping(points,options={}){
  const iterator=clusterSteps(points,options);let step;
  do{step=iterator.next();}while(!step.done);return step.value;
}
