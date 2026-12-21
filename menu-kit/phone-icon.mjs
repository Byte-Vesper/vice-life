// Draw the Vice Life sunset as a small native phone icon. No external game assets.
import {drawIcon} from './draw-icon.mjs';
const path=new URL('../resources/coop-deliveries/sunrise.luau',import.meta.url);
const ink=[12,43,46,255],sea=[128,228,198,255],sun=[255,153,84,255],cream=[255,241,197,255];
function pixel(x,y){
  const dx=Math.abs(x-64);
  if(Math.hypot(Math.max(0,dx-36),Math.max(0,Math.abs(y-64)-36))>28)return [0,0,0,0];
  if(y<64&&Math.hypot(dx,y-64)<46&&!(y>49&&y<53)&&!(y>57&&y<61))return sun;
  if(y>68&&y<104){
    const t=y-68;
    if(dx<6+t*.89)return dx>3+t*.75?cream:(dx<1+t*.042&&(t<6||t>11&&t<19||t>26)?sun:ink);
    if(dx<47-t*.2&&(t<5||t>10&&t<16||t>23&&t<29))return sea;
  }
  return ink;
}
drawIcon({path,source:'phone-icon.mjs',symbol:'DeliveryPhoneIcon',pixel});
