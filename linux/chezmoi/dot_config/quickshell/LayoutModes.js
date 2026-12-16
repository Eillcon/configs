.pragma library

// Supported layout names already used by the desktop and documented in Mango config.
function definitions() {
    return [
        {id:"tile",name:"Master stack",rects:[[0,0,.54,1],[.58,0,.42,.48],[.58,.52,.42,.48]]},
        {id:"grid",name:"Grid",rects:[[0,0,.48,.48],[.52,0,.48,.48],[0,.52,.48,.48],[.52,.52,.48,.48]]},
        {id:"monocle",name:"Monocle",rects:[[0,0,1,1]]},
        {id:"scroller",name:"Scroller",rects:[[0,0,.18,1],[.22,0,.56,1],[.82,0,.18,1]]},
        {id:"vertical_tile",name:"Vertical tile",rects:[[0,0,1,.48],[0,.52,.48,.48],[.52,.52,.48,.48]]},
        {id:"center_tile",name:"Centred master",rects:[[0,0,.22,1],[.26,0,.48,1],[.78,0,.22,1]]},
        {id:"deck",name:"Deck",rects:[[0,0,.54,1],[.58,0,.36,.90],[.64,.10,.36,.90]]},
        {id:"vertical_scroller",name:"Vertical scroller",rects:[[0,0,1,.18],[0,.22,1,.56],[0,.82,1,.18]]}
    ];
}
function order(value) {
    const known=definitions().map(x=>x.id);
    if(!Array.isArray(value))return known;
    const clean=[...new Set(value.filter(x=>known.includes(x)))];
    return clean.length?clean:known;
}
function move(items,index,delta) {
    const next=items.slice(), to=index+delta;
    if(index<0||index>=items.length||to<0||to>=items.length)return next;
    [next[index],next[to]]=[next[to],next[index]];
    return next;
}
