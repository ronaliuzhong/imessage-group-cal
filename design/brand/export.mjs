// Run from the repo root with node design/brand/export.mjs (uses Next's sharp).
import fs from "node:fs";
import sharp from "sharp";
const icon = fs.readFileSync("design/brand/icon.svg");
const mark = fs.readFileSync("design/brand/wordmark.svg","utf8");

async function exportBrand() {
  fs.mkdirSync("public", {recursive:true});
  fs.writeFileSync("public/coucal.svg",mark);
  fs.writeFileSync("src/app/icon.svg",icon);
  for (const target of ["GroupCal","GroupCalMessages"]) {
    const catalog = "ios/"+target+"/Assets.xcassets";
    const set = catalog+"/Wordmark.imageset";
    fs.mkdirSync(set,{recursive:true});
    const images = [];
    for (const dark of [false,true]) {
      const filename = dark ? "light-ink.svg" : "ink.svg";
      const svg = dark ? mark.replaceAll("#241D18","#F9EEDD").replaceAll("#427FAD","#649AC2") : mark;
      fs.writeFileSync(set+"/"+filename,svg);
      images.push({idiom:"universal",filename,...(dark ? {appearances:[{appearance:"luminosity",value:"dark"}]} : {})});
    }
    fs.writeFileSync(set+"/Contents.json",JSON.stringify({images,info:{version:1,author:"xcode"},properties:{"preserves-vector-representation":true}},null,2));
    const folder = catalog+(target==="GroupCal" ? "/AppIcon.appiconset/" : "/iMessage App Icon.stickersiconset/");
    for (const {filename} of JSON.parse(fs.readFileSync(folder+"Contents.json")).images) {
      const file = folder+filename;
      const {width,height} = await sharp(file).metadata();
      const png = await sharp(icon,{density:288}).resize(width,height,{fit:"contain",background:"#F9EEDD"}).removeAlpha().png().toBuffer();
      fs.writeFileSync(file,png);
    }
  }
}
exportBrand().catch(error => {console.error(error);process.exitCode=1});
