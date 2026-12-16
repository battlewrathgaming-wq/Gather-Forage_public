'use strict';
// Classification of material families only. These rules never establish an acquisition method.
// Numeric class/subclass comes from captured ForeverDB item[5]/item[6]. Narrow groups
// below are explicit item-ID classifications, reviewed against the pinned item identities.
const {sha,json}=require('./common.cjs');
const definitions={
  plants:'Plants and herbs',leather:'Leather, hides and scales',cloth:'Cloth and thread',
  metal_stone:'Metal and stone',ore:'Ore',bars:'Bars',gems:'Gems and pearls',
  cooking:'Cooking ingredients',food:'Food ingredients',parts:'Parts',elemental:'Elemental materials',
  enchanting:'Enchanting materials',crafted:'Crafted components',unclassified:'Other materials',
};
const subtypes={1:'parts',5:'cloth',6:'leather',7:'metal_stone',8:'food',9:'plants',10:'elemental',12:'enchanting'};
const explicit={
  ore:[2770,2771,2772,2775,2776,3858,7911,10620,11370,18562,248815],
  bars:[2840,2841,2842,3575,3576,3577,3859,3860,6037,11371,12359,12360,12655,249726,251290,251291],
  gems:[774,818,1206,1210,1529,1705,3864,4611,5498,5500,7909,7910,7971,11382,11754,12361,12363,12364,12799,12800,13926,19774],
};
const revision=sha(json({definitions,subtypes,explicit}));
function classify(itemID,item){
  const tags=[],evidence=[];
  if(item.itemClass===7&&subtypes[item.itemSubclass]){tags.push(subtypes[item.itemSubclass]);evidence.push('foreverdb_item_class');}
  for(const [tag,ids] of Object.entries(explicit))if(ids.includes(+itemID)){tags.push(tag);evidence.push('explicit_item_ids');}
  if(item.professionIDs.includes(185)){tags.push('cooking');evidence.push('recipe_use');}
  if(item.craftedBy.length){tags.push('crafted');evidence.push('recipe_output');}
  if(!tags.length)tags.push('unclassified');
  return {tags:[...new Set(tags)].sort(),evidence:[...new Set(evidence)].sort()};
}
module.exports={definitions,subtypes,explicit,revision,classify};
