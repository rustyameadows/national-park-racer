const fs=require('node:fs'),crypto=require('node:crypto'),path=require('node:path'),zlib=require('node:zlib');
const terrain=require(process.argv[2]||'./site/dist/survey.js');
let count=0,items=0,delivery=0,decoded=0;
function verify(file){
 const encoded=fs.readFileSync(file);
 const checks=fs.readFileSync(file.slice(0,-4)+'.checks','utf8').trim().split('\n');
 const decoder=terrain();
 decoder.load(zlib.gunzipSync(encoded));
 if(decoder.remaining()!==checks.length)throw Error(file+' mismatched block count');
 for(const line of checks){
  const [id,expected]=line.split(' ');
  const value=decoder.take(+id);
  const hash=crypto.createHash('sha256').update(value).digest('hex');
  if(hash!==expected)throw Error('Decoded bytes differ from source geometry '+file+' '+line);
  items++;decoded+=value.length;
 }
 delivery+=encoded.length;count++;
}
for(const root of ['geometry','zones/JOTR','zones/OLYM','zones/YOSE']){
 for(const file of fs.readdirSync(root).filter(n=>n.endsWith('.bin')))verify(path.join(root,file));
}
console.log('Verified',count,'geometry files,',items,'batches,',decoded,'decoded bytes,',delivery,'download bytes.');
