'use strict'
// Generate private, temporary Lua payloads from the same frozen evidence for every layout.
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const {readJSON, verify} = require('../../dbslim/lib/common.cjs')

function literal(value) {
  if (value === null) return 'false' // preserve unknown, including in arrays
  if (typeof value === 'string') {
    assert(!/[\x00-\x1f]/.test(value))
    return JSON.stringify(value)
  }
  if (Array.isArray(value)) return '{' + value.map(literal).join(',') + '}'
  if (typeof value === 'object') {
    return '{' + Object.entries(value).map(([k,v]) => {
      const key = /^\d+$/.test(k) ? k : literal(k)
      return '[' + key + ']=' + literal(v)
    }).join(',') + '}'
  }
  assert(Number.isFinite(value) || typeof value === 'boolean')
  return String(value)
}

module.exports = function generate(out,root=path.resolve(__dirname, '../builds/forever-001')) {
  const manifest = readJSON(path.join(root, 'manifest.json'))
  verify(root, manifest)
  function read(name) {
    const data = readJSON(path.join(root, name + '.json'))
    assert.equal(data.revision, manifest.revision)
    return data
  }
  const index = read('index')
  const first = [1413,1411,1412]
  const maps = [...first, ...Object.keys(index.zones).map(Number).filter(id => !first.includes(id))]
  assert.equal(new Set(maps).size, 48)
  const items = {}, ranks = {}
  for (const [id,{zones,...item}] of Object.entries(index.items)) {
    items[id] = item
    ranks[id] = zones
  }
  const bytes = {}
  function emit(name, expr) {
    const source = 'return ' + expr + '\n'
    fs.writeFileSync(path.join(out,name+'.lua'), source, {flag:'wx'})
    bytes[name] = Buffer.byteLength(source)
  }
  const catalog = literal({revision:index.revision,items,zones:index.zones})
  const rankings = literal(ranks)
  emit('maps',literal(maps))
  emit('catalog',catalog)
  emit('ranks',rankings)
  // One string per material. A missing rate must survive separately from zero.
  const byItem = {}
  const fields = ['sources','positions','locations','sites','highest','nodeLocations']
  for (const [id,summaries] of Object.entries(ranks)) {
    byItem[id] = Object.entries(summaries).map(([map,row]) => {
      assert.deepEqual(Object.keys(row).sort(),[...fields].sort())
      const values = fields.map(k=>row[k] === null && k === 'highest' ? -1 : row[k])
      assert(values.every(Number.isSafeInteger))
      return [map,...values].join(',')
    }).join(';')
  }
  emit('byItem',literal(byItem))
  const zones = []
  for (const id of maps) {
    const zone = read('zones/'+id), locations = read('positions/'+id)
    assert.equal(zone.id,id)
    assert.equal(locations.id,id)
    const rows = literal(zone), points = literal(locations)
    const combined = '{rows='+rows+',positions='+points+'}'
    emit('rows'+id, rows)
    emit('points'+id, points)
    emit('zone'+id, combined)
    zones.push('['+id+']=function() return '+combined+' end')
    for (const item of Object.values(zone.items)) {
      item.links = item.links.flatMap(link => {
        assert.deepEqual(Object.keys(link).sort(), ['key','method','rate'])
        return [link.key,link.method,link.rate]
      })
    }
    emit('packed'+id, '{rows='+literal(zone)+',positions='+points+'}')
  }
  const head = '{catalog='+catalog+',ranks='+rankings+',zones={'
  emit('factory',head+zones.join(',')+'}}')
  emit('world',head+zones.map(z=>z.replace('=function()', '=(function()')+')()').join(',')+'}}')
  return {revision:index.revision,bytes}
}
module.exports.literal = literal
