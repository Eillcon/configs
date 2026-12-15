.pragma library

function get(text, section, key, fallback) {
    let current="";
    for(const line of text.split("\n")){
        const header=/^\s*\[([A-Za-z_]+)\]\s*(?:#.*)?$/.exec(line);
        if(header){current=header[1];continue}
        if(current!==section)continue;
        const m=/^\s*([A-Za-z_]+)\s*=\s*(.*?)\s*(?:#.*)?$/.exec(line);
        if(m&&m[1]===key){
            if(m[2]==="true"||m[2]==="false")return m[2]==="true";
            if(/^-?\d+(?:\.\d+)?$/.test(m[2]))return Number(m[2]);
            if(/^"[^"]*"$/.test(m[2]))return m[2].slice(1,-1);
        }
    }
    return fallback;
}
function set(text,section,key,value) {
    const lines=text.split("\n");
    let current="";
    for(let i=0;i<lines.length;i++){
        const header=/^\s*\[([A-Za-z_]+)\]\s*(?:#.*)?$/.exec(lines[i]);
        if(header){current=header[1];continue}
        const m=/^\s*([A-Za-z_]+)\s*=/.exec(lines[i]);
        if(current===section&&m&&m[1]===key){
            if(typeof value==="string"&&/["\\\r\n]/.test(value))throw Error("Use a simple quoted font name");
            if(typeof value==="number"&&!Number.isFinite(value))throw Error("Invalid number");
            lines[i]=key+" = "+(typeof value==="string"?JSON.stringify(value):String(value));
            return lines.join("\n");
        }
    }
    throw Error("Missing style key: "+section+"."+key);
}
