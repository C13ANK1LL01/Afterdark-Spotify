globalThis.AD = (() => {
  const catalog=globalThis.AD_CATALOG, map=new Map(catalog.map(x=>[x.id,x])), base=catalog.find(x=>x.name==='Afterdark Graphite').id;
  const defaults=()=>({version:1,theme:base,icon:'default',enabled:true,motion:true,custom:{},favorites:{theme:[],icon:[]}});
  const hex=v=>typeof v==='string'&&/^#[0-9a-f]{6}$/i.test(v);
  function clean(v){
    const d=defaults(); if(!v||typeof v!=='object')return d;
    for(const k of ['theme','icon'])if(map.has(v[k])||(k==='icon'&&v[k]==='default'))d[k]=v[k];
    for(const k of ['enabled','motion'])if(typeof v[k]==='boolean')d[k]=v[k];
    for(const k of ['bg','panel','accent','edge'])if(hex(v.custom?.[k]))d.custom[k]=v.custom[k];
    for(const k of ['theme','icon'])if(Array.isArray(v.favorites?.[k]))d.favorites[k]=[...new Set(v.favorites[k].filter(x=>map.has(x)))];
    return d;
  }
  function palette(s){const [bg,panel,accent,edge]=map.get(s.theme).colors;return {bg,panel,accent,edge,...s.custom}}
  const rgb=hex=>[1,3,5].map(i=>parseInt(hex.slice(i,i+2),16)).join(',');
  function fg(c){
    const v=[1,3,5].map(i=>parseInt(c.slice(i,i+2),16)/255).map(x=>x<=.04045?x/12.92:((x+.055)/1.055)**2.4);
    return (.2126*v[0]+.7152*v[1]+.0722*v[2])>.179?'#101010':'#ffffff';
  }
  return {catalog,map,defaults,clean,palette,rgb,fg};
})();
