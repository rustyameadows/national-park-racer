// Undo the column shuffle in blocks.py. Integrate only the byte planes
// that were cheaper to store as differences. Each chunk is independent,
// so a late terrain upload has the same output as a mapped startup buffer.
export function unpack(data,out,off,n,width,steps=0){
 if(!width){out.set(data,off);return}
 if(data.length!==width*n||off<0||off+width*n>out.length)throw Error('Unexpected geometry size');
 if(steps&&width>32)throw Error('Invalid step mask');
 if(width<320){
  for(let i=0;i<width;i++){
   let ptr=off+i;
   const end=(i+1)*n;
   if((steps>>>i)&1){
    let sum=0;
    for(let j=i*n;j<end;j++,ptr+=width){
     sum=(sum+data[j])&255;out[ptr]=sum;
    }
   }else{
    for(let j=i*n;j<end;j++,ptr+=width)out[ptr]=data[j];
   }
  }
 }else{
  for(let j=0;j<n;j++){
   for(let i=0,ptr=j*width+off;i<width;i++,ptr++)out[ptr]=data[i*n+j];
  }
 }
}
