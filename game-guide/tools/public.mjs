// Produce a separate, static Game Guide. Use only files this build emitted.
// Original game captures stay at an immutable revision of the public repository.
import {execFileSync} from 'node:child_process';
import {readFileSync,writeFileSync,copyFileSync,statSync,mkdirSync,readdirSync,existsSync,lstatSync} from 'node:fs';
import {join,dirname,relative,resolve} from 'node:path';
import {createHash} from 'node:crypto';
import assert from 'node:assert/strict';

export function publicGuide({repo,out,folder,documents,linked}){
  assert(folder&&folder!=='--','Specify the destination after --public-out');
  const dest=resolve(folder);
  assert(dest!==resolve(out)&&!dest.startsWith(out+'/')&&!resolve(out).startsWith(dest+'/'));
  const git=(...args)=>execFileSync('git',args,{cwd:repo,encoding:'utf8',maxBuffer:32<<20}).trimEnd();
  const revision=git('rev-parse','refs/remotes/origin/main');
  const tree=new Map(git('ls-tree','-rz',revision).split('\0').filter(Boolean).map(row=>{
    const [spec,path]=row.split('\t');
    return [path,spec.split(' ')[2]];
  }));
  const origin='https://raw.githubusercontent.com';
  const raw=origin+'/rustyameadows/national-park-racer/'+revision+'/';
  const remote=new Map(),local=new Set(documents);
  // Keep navigation, icon sheets, interface thumbnails, generated maps,
  // audio and the 3D viewer on the Site itself. Fonts have a separate allowlist.
  for(const [file,source] of linked){
    if(/^(?:icons|previews|paths|game|sound)\//.test(file)||file==='stone.bin'||
        /^fonts\/(?:Junicode2-Variable-(?:Roman|Italic)\.woff2|OFL\.txt)$/.test(file)){
      local.add(file);
      continue;
    }
    const key=relative(repo,resolve(source));
    assert(/\.(?:webp|png|jpg|mp4)$/i.test(key)&&tree.has(key),'Unknown public media file '+key);
    // In particular, refuse to link to an earlier render with the same name.
    const bytes=readFileSync(source);
    const blob=createHash('sha1').update('blob '+bytes.length+'\0').update(bytes).digest('hex');
    assert.equal(blob,tree.get(key),'Publish the media on main first '+key);
    remote.set('/'+file,raw+key.split('/').map(encodeURIComponent).join('/'));
  }
  const used=new Set();
  function rewrite(html){
    return html.replace(/<link rel="preload" as="font" [^>]*href="\/fonts\/AlloVariable\.ttf">/g,'')
      .replace('<head>','<head>\n<meta name="referrer" content="no-referrer">\n<link rel="preconnect" href="'+origin+'">')
      .replace(/\b(src|href|poster)="(\/[^"]+)"/g,(match,attr,path)=>{
        if(remote.has(path)){
          used.add(path);
          return attr+'="'+remote.get(path)+'"';
        }
        const url=path.split(/[?#]/)[0];
        const file=url.endsWith('/')?url+'index.html':url;
        assert(local.has(file.slice(1)),'Missing public target '+path);
        return match;
      });
  }
  if(existsSync(dest)){
    for(const file of readdirSync(dest,{recursive:true})){
      const stat=lstatSync(join(dest,file));
      assert(stat.isDirectory()||stat.isFile()&&local.has(file),'Use a clean, dedicated directory. Unexpected file '+file);
    }
  }
  let size=0;
  for(const file of local){
    assert(!file.includes('..')&&!file.startsWith('/')&&!file.startsWith('.'),file);
    const input=join(out,file),target=join(dest,file);
    mkdirSync(dirname(target),{recursive:true});
    if(documents.has(file)){
      assert(/\.(?:html|css|js|svg)$/.test(file),file);
      let text=readFileSync(input,'utf8');
      if(file.endsWith('.html'))text=rewrite(text);
      if(file==='book.css')text=text.replace('url("/fonts/AlloVariable.ttf") format("truetype"),','');
      assert(!/AlloVariable\.ttf|\/Users\/|file:\/\/|127\.0\.0\.1|localhost:/.test(text),'Private reference in '+file);
      writeFileSync(target,text);
    }else copyFileSync(input,target);
    size+=statSync(target).size;
  }
  assert.equal(used.size,remote.size,'Unused media in public build');
  console.log(`Guide export · ${local.size} files (${Math.ceil(size/2**20)} MiB) · ${used.size} original media at ${revision}`);
}
