import { readFileSync,writeFileSync,existsSync,mkdtempSync,cpSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { execSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
process.chdir(fileURLToPath(new URL('.',import.meta.url)));
const tmp=mkdtempSync(join(tmpdir(),'bejo-'));
if(!existsSync('ios')||!existsSync('android')){
 execSync('flutter create --no-pub --org id.bejomobil --project-name bejo --platforms=android,ios .',{cwd:tmp,stdio:'inherit'});
 for(const p of ['android','ios','.metadata']) if(!existsSync(p))cpSync(join(tmp,p),p,{recursive:true});
}
function change(file,marker,find,replace){
 let s=readFileSync(file,'utf8');
 if(!s.includes(marker)){
  const next=s.replace(find,replace);
  if(next===s)throw Error('Cek template Flutter '+file);
  writeFileSync(file,next);
 }
}
const manifest='android/app/src/main/AndroidManifest.xml';
change(manifest,'android.permission.INTERNET','<application','<uses-permission android:name="android.permission.INTERNET"/>\n    <application android:allowBackup="false"');
change(manifest,'Bejo Staff','android:label="bejo"','android:label="Bejo Staff"');
const plist='ios/Runner/Info.plist';
change(plist,'NSPhotoLibraryUsageDescription',/<\/dict>\s*<\/plist>/,'<key>NSPhotoLibraryUsageDescription</key><string>Pilih foto mobil atau nota.</string>\n</dict>\n</plist>');
change(plist,'Bejo Owner',/(<key>CFBundleDisplayName<\/key>\s*<string>)[^<]*/,'$1Bejo Owner');
const project='ios/Runner.xcodeproj/project.pbxproj';
writeFileSync(project,readFileSync(project,'utf8').replace(/IPHONEOS_DEPLOYMENT_TARGET = (1[0-4]\.\d);/g,'IPHONEOS_DEPLOYMENT_TARGET = 15.0;'));
execSync('flutter pub get',{stdio:'inherit'});
