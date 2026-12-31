import { MIN } from './schedule.js';
import { walkBetween } from './agenda.js';

/* ---------- leave-time reminders for the iOS app (pure; `data` is the loaded schedule) ---------- */
export const LEAD=5*MIN;        // notice before you have to set off
export const MAX_REMINDERS=60;  // iOS keeps at most 64 pending notifications per app
// items: blocks + starred sessions sorted by start. here: the "I'm at" room, or null. fmt: formats an instant.
// The next item is walked to from `here`, as on screen; later ones from wherever the item before them is.
// Returns [{at,title,body}], soonest first. A reminder whose moment has passed is dropped, never sent late.
export function leaveReminders(data,items,here,now,fmt){
  const out=[], next=items.find(x=>x.start>now);
  for(const it of items){
    if(it.start<=now) continue;
    const prev=items.filter(x=>x.start<it.start&&x.venue).pop()?.venue||null;
    const from=it.start===next.start?here||prev:prev||here;
    const w=walkBetween(data,from,it.venue)||0, leave=it.start-w*MIN, at=leave-LEAD;
    if(at<=now) continue;
    const room=(data.venues.find(v=>v.id===it.venue)||{}).name||it.place||'';
    out.push(w?{at,title:`Leave by ${fmt(leave)}: ${it.title}`,body:`${w} min walk to ${room}. Starts ${fmt(it.start)}.`}
      :{at,title:`Starts ${fmt(it.start)}: ${it.title}`,body:room});
  }
  return out.sort((a,b)=>a.at-b.at).slice(0,MAX_REMINDERS);
}
