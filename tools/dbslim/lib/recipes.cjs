'use strict';
const {integer}=require('./tables.cjs');
const PROFESSIONS={40:'Poisons',129:'First Aid',164:'Blacksmithing',165:'Leatherworking',171:'Alchemy',182:'Herbalism',185:'Cooking',186:'Mining',197:'Tailoring',202:'Engineering',333:'Enchanting',356:'Fishing',393:'Skinning',3012:'Comprehension'};
const values=t=>[...t.records.values()];
function learning(db){
  const trainer=new Map(),items=new Map();
  function add(map,spell,value){const rows=map.get(spell)||[];rows.push(value);map.set(spell,rows);}
  for(const id of db.keys('trainer'))for(const teaching of Object.keys(db.get('trainer',id)?.s||{})){
    const spell=Number(db.get('tspell',teaching)?.learn||teaching);add(trainer,spell,{npcID:Number(id),teachingSpell:Number(teaching)});
  }
  for(const id of db.keys('ieff'))for(const e of Object.values(db.get('ieff',id)||{}))if(e[2]===6&&e[1]>0){const spell=Number(db.get('tspell',e[1])?.learn||e[1]);add(items,spell,{itemID:Number(id),teachingSpell:e[1]});}
  return {trainer,items};
}
function normalize(tables,db){
  const learn=learning(db),reagents=new Map(),effects=new Map(),groups=new Map(),exclusions=[],conflicts=[];
  const categories=new Map(values(tables.TradeSkillCategory).map(r=>[Number(r.ID),r]));
  function excludedCategory(id){const visited=new Set();while(id){if(visited.has(id))throw Error('Category parent cycle');visited.add(id);const r=categories.get(id);if(!r)return 'missing_category';if(/season of discovery/i.test(r.Name_lang||''))return 'season_of_discovery';id=Number(r.ParentTradeSkillCategoryID||0);}return null;}
  for(const r of values(tables.SpellReagents)){
    const spell=integer(r.SpellID,'reagent spell',1),list=[];
    for(let i=0;i<8;i++){const id=Number(r['Reagent_'+i]||0),count=Number(r['ReagentCount_'+i]||0);if(id>0&&count>0){integer(id,'ingredient',1);integer(count,'quantity',1);list.push({itemID:id,quantity:count});}}
    if(!list.length)continue;
    const merged={};for(const x of list)merged[x.itemID]=(merged[x.itemID]||0)+x.quantity;
    const canonical=Object.entries(merged).map(([itemID,quantity])=>({itemID:Number(itemID),quantity})).sort((a,b)=>a.itemID-b.itemID);
    const rows=reagents.get(spell)||[];rows.push({recordID:Number(r.ID),ingredients:canonical});reagents.set(spell,rows);
  }
  for(const r of values(tables.SpellEffect)){if(Number(r.DifficultyID)!==0)continue;const spell=Number(r.SpellID),rows=effects.get(spell)||[];rows.push(r);effects.set(spell,rows);}
  for(const r of values(tables.SkillLineAbility)){
    const profession=Number(r.SkillLine);if(!PROFESSIONS[profession])continue;
    const spell=integer(r.Spell,'profession spell',1),category=Number(r.TradeSkillCategoryID||0);
    let reason=Number(r.AcquireMethod)===3?'acquire_method_3_unavailable':!category?'no_crafting_category':excludedCategory(category);
    if(!reason&&!reagents.has(spell))reason='no_positive_item_reagents';
    if(reason){exclusions.push({abilityID:Number(r.ID),spellID:spell,professionID:profession,reason});continue;}
    const rows=groups.get(spell)||[];rows.push(r);groups.set(spell,rows);
  }
  const recipes={},ingredients={};
  for(const [spell,abilityRows] of [...groups].sort((a,b)=>a[0]-b[0])){
    const reagentRows=reagents.get(spell),variants=new Set(reagentRows.map(r=>JSON.stringify(r.ingredients)));
    if(variants.size!==1){conflicts.push({spellID:spell,reason:'conflicting_reagent_records',recordIDs:reagentRows.map(r=>r.recordID)});continue;}
    const used=reagentRows[0].ingredients,outputRows=(effects.get(spell)||[]).filter(r=>Number(r.Effect)===24&&Number(r.EffectItemType)>0);
    const outputIDs=[...new Set(outputRows.map(r=>Number(r.EffectItemType)))].sort((a,b)=>a-b);
    const professionIDs=[...new Set(abilityRows.map(r=>Number(r.SkillLine)))].sort((a,b)=>a-b);
    const trainers=learn.trainer.get(spell)||[],teachingItems=learn.items.get(spell)||[];
    const recipe={spellID:spell,name:tables.SpellName.records.get(spell)?.Name_lang||null,professionIDs,abilityIDs:abilityRows.map(r=>Number(r.ID)).sort((a,b)=>a-b),acquireMethods:[...new Set(abilityRows.map(r=>Number(r.AcquireMethod)))].sort((a,b)=>a-b),ingredients:used,outputItemIDs:outputIDs,effectTypes:[...new Set((effects.get(spell)||[]).map(r=>Number(r.Effect)))].sort((a,b)=>a-b),kind:outputIDs.length?'creates_item':'spell_only',availability:'client_candidate_unverified',learning:{trainer:trainers,items:teachingItems,status:trainers.length?(teachingItems.length?'both':'trainer'):teachingItems.length?'item':'unresolved'}};
    recipes[spell]=recipe;
    for(const r of used){const entry=ingredients[r.itemID]??={itemID:r.itemID,recipeIDs:[],professionIDs:[]};entry.recipeIDs.push(spell);entry.professionIDs=[...new Set([...entry.professionIDs,...professionIDs])].sort((a,b)=>a-b);}
  }
  const unmatchedTrainers=[...learn.trainer.keys()].filter(spell=>db.get('skt',spell)&&!recipes[spell]).sort((a,b)=>a-b);
  const excludedCounts={};for(const e of exclusions)excludedCounts[e.reason]=(excludedCounts[e.reason]||0)+1;
  const materialRows=Object.values(ingredients);
  const catchment={multipleRecipes:materialRows.filter(i=>i.recipeIDs.length>1).length,multipleProfessions:materialRows.filter(i=>i.professionIDs.length>1).length,singleRecipe:materialRows.filter(i=>i.recipeIDs.length===1).map(i=>({itemID:i.itemID,spellID:i.recipeIDs[0],professionIDs:i.professionIDs})),note:'Counts describe the extracted catalogue, not proof of universal coverage. Shared inputs can survive a missed recipe; missing all uses still misses a material.'};
  return {recipes,ingredients,report:{recipes:Object.keys(recipes).length,ingredients:Object.keys(ingredients).length,catchment,spellOnly:Object.values(recipes).filter(r=>r.kind==='spell_only').length,learning:Object.fromEntries(['trainer','item','both','unresolved'].map(k=>[k,Object.values(recipes).filter(r=>r.learning.status===k).length])),professionCounts:Object.fromEntries(Object.entries(PROFESSIONS).map(([id,name])=>[id,{name,recipes:Object.values(recipes).filter(r=>r.professionIDs.includes(+id)).length}])),excludedCounts,exclusions:exclusions.sort((a,b)=>a.abilityID-b.abilityID),conflicts,unmatchedTrainerProfessionSpells:unmatchedTrainers,automaticLearning:'AcquireMethod values retained; no unverified automatic-grant inference'}};
}
module.exports={normalize,PROFESSIONS,learning};
