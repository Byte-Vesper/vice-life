// Draw the City Guide map pin as a small native phone icon. No external game assets.
import {drawIcon} from './draw-icon.mjs';
const path=new URL('../resources/vice-places/pin.luau',import.meta.url);
const ink=[12,43,46,255],sea=[128,228,198,255],sun=[255,153,84,255],cream=[255,241,197,255];
function pixel(x,y){
  const dx=Math.abs(x-64);
  if(Math.hypot(Math.max(0,dx-36),Math.max(0,Math.abs(y-64)-36))>28)return [0,0,0,0];
  const road=Math.abs(y-102+(x-60)*.28);
  if(y>81&&y<110&&dx<48&&road<2.6)return sea;
  if(y>81&&y<110&&dx<48&&Math.abs(y-87-(x-64)*.45)<2.5)return cream;
  const d=Math.hypot(dx,y-49);
  if(d<12)return ink;
  if(d<18)return cream;
  if(d<33||(y>56&&y<=98&&dx<(98-y)*.81))return sun;
  return ink;
}
drawIcon({path,source:'city-icon.mjs',symbol:'CityPinIcon',pixel});
