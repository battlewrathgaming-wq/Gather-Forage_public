'use strict'
const path = require('node:path')
const fs = require('node:fs')
const assert = require('node:assert/strict')
const {readJSON,write,verify} = require('../dbslim/lib/common.cjs')
const {compile} = require('./compile.cjs')

function check(dir, files) {
  const manifest=readJSON(path.join(dir,'manifest.json'))
  verify(dir,manifest)
  assert.equal(fs.readFileSync(path.join(dir,'manifest.json'),'utf8'),files.get('manifest.json'),
    'Index inputs or contents have changed. Use a new build name.')
}

function build(label,checkOnly) {
  if (!/^[A-Za-z0-9][A-Za-z0-9._-]*$/.test(label)) throw Error('Invalid build name')
  const parent=path.join(__dirname,'builds'), dest=path.join(parent,label)
  if (!checkOnly && fs.existsSync(dest)) throw Error('Build exists. Use --check or choose a new build name.')
  const files=compile({spots:process.argv.includes('--spots')})
  if (checkOnly) check(dest,files)
  else {
    fs.mkdirSync(parent,{recursive:true})
    const stage=fs.mkdtempSync(path.join(parent,'.pending-'))
    for (const [name,bytes] of files) write(stage,name,bytes)
    check(stage,files)
    fs.renameSync(stage,dest)
  }
  const {revision,sizes,totals}=JSON.parse(files.get('report.json'))
  console.log(checkOnly?'Verified':'Built',label,revision,sizes,totals)
}
if (require.main===module) {
  const [action='--build',label='forever-001',...extra]=process.argv.slice(2).filter(a=>a!=='--spots')
  if (!['--check','--build'].includes(action)||extra.length) throw Error('Expected --build NAME or --check NAME')
  build(label,action==='--check')
}
module.exports={check}
