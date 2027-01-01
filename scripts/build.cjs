// Publishes only the browser files. SQL, tests and server functions never reach the website.
const fs=require('fs'),path=require('path'),root=path.join(__dirname,'..'),out=path.join(root,'dist');
fs.rmSync(out,{recursive:true,force:true});
for(const f of ['index.html','styles.css','config.js','rules.js','app.js','pages.js','sw.js','manifest.webmanifest','_headers','vendor','icons']) fs.cpSync(path.join(root,f),path.join(out,f),{recursive:true});
fs.writeFileSync(path.join(out,'404.html'),'<!DOCTYPE html><title>Not found</title><p>Page not found. <a href="/">Open Empower to Blossom</a></p>');
console.log('Built dist');
