#if TURBO
const string Snapshot = "https://ydoowoody.github.io/NewsFlash-Feed/turbo.txt";
const string Channel = "UCNl5T29xa_Md8xHqTgzFj5A";
#else
const string Snapshot = "https://ydoowoody.github.io/NewsFlash-Feed/tm2.txt";
const string Channel = "UCJzP1QG5mSRKEjZb6UpeguQ";
#endif

// Never use remote URLs or markup as UI input.
bool ValidId(string id) {
    if (id.Length != 11) return false;
    for (uint i = 0; i < 11; i++) {
        int c = id[i];
        if ((c < 48 || c > 57) && (c < 65 || c > 90) &&
            (c < 97 || c > 122) && c != 45 && c != 95) return false;
    }
    return true;
}

bool Digits(string s) {
    if (s.Length == 0) return false;
    for (int i = 0; i < s.Length; i++)
        if (s[i] < 48 || s[i] > 57) return false;
    return true;
}

bool RaceTime(string s) {
    auto halves = s.Split(".");
    if (halves.Length != 2 || halves[1].Length != 3 || !Digits(halves[1])) return false;
    auto clock = halves[0].Split(":");
    if (clock.Length > 2) return false;
    if (clock.Length == 2 && (!Digits(clock[0]) || clock[0].Length > 2)) return false;
    string sec = clock[clock.Length - 1];
    return Digits(sec) && (sec.Length == 2 ? sec[0] < 54 : sec.Length == 1 && clock.Length == 1);
}

string Caption(string title) {
    if (title.Length > 180) return "";
    auto words = title.Split(" ");
#if TURBO
    if (!title.StartsWith("Trackmania Turbo #") || words.Length < 5 ||
        words[2].Length != 4 || !Digits(words[2].SubStr(1)) || words[3] != "-") return "";
    string track = words[2];

    if (track == "#000" || track > "#200" || words.Length < 8 || words[5] != "by" ||
        !title.EndsWith(" [WR]") || !RaceTime(words[4])) return "";
    return track + "   /   " + words[4];
#else
    if (words.Length < 6 || (words[0] != "Trackmania²" && words[0] != "Trackmania2") ||
        (words[1] != "Canyon" && words[1] != "Stadium" && words[1] != "Lagoon" && words[1] != "Valley")) return "";
    string code = words[2];
    if (code.Length != 3 || code[0] < 65 || code[0] > 69 || !Digits(code.SubStr(1)) ||
        code.SubStr(1) == "00" || code.SubStr(1) > "15") return "";
    if (!RaceTime(words[3]) || words[4] != "by" || words[5] == "" ||
        (words.Length != 6 && (words.Length != 7 || words[6] != "[WR]"))) return "";
    return words[1] + " " + code + "   /   " + words[3];
#endif
}

string Driver(string title) {
    auto parts = title.Split(" by ");
    if (parts.Length != 2) return "";
    string name = parts[1].Split(" [WR]")[0].Trim();
    if (name.Length == 0 || name.Length > 36 || name.Contains("$") || name.Contains("##")) return "";
    for (int i = 0; i < name.Length; i++)
        if (name[i] < 32 || name[i] == 127) return "";
    return name;
}

[Setting hidden]
bool enabled = true;
uint generation = 0;
UI::Texture@ photo;
string driver, record, videoId, uploadDay, improvement;
int64 nextTry = 0;
int64 verifiedAt = 0;
uint failures = 0;
bool cachedWR = false, resumePending = false;
// Openplanet persists validated metadata. Never store URLs, XML or images.
[Setting hidden]
string SavedUpload = "";

// The saved deadline also covers a plugin reload during a pending request.
[Setting hidden]
string SavedSchedule = "";
int64 retryUntil = 0;
bool scheduleRead = false, resumeChecked = false;
uint64 lastPoll = 0;

void SaveState() {
    SavedSchedule = "" + nextTry + "|" + failures;
    try { Meta::SaveSettings(); } catch { }
}

void ReadSchedule() {
    scheduleRead = true;
    auto parts = SavedSchedule.Split("|");
    if (parts.Length != 2 || parts[0].Length > 11 || !Digits(parts[0]) ||
        parts[1].Length != 1 || !Digits(parts[1])) return;
    uint count = Text::ParseUInt(parts[1]);
    if (count > 4) return;
    nextTry = Text::ParseInt64(parts[0]);
    failures = count;
}

// IMF-fixdate is in GMT. Compare UTC timestamps without a local-time conversion.
int64 RetryDeadline(string value) {
    string s = value.Trim();
    if (s.Length <= 10 && Digits(s)) return Time::Stamp + Text::ParseInt64(s);
    if (s.Length != 29 || !s.EndsWith(" GMT")) return 0;
    auto p = s.Split(" ");
    if (p.Length != 6 || p[2].Length != 3 || p[1].Length != 2 || p[3].Length != 4 ||
        !Digits(p[1]) || !Digits(p[3])) return 0;
    string months = "JanFebMarAprMayJunJulAugSepOctNovDec";
    int pos = months.IndexOf(p[2]);
    if (pos < 0 || pos % 3 != 0) return 0;
    auto h = p[4].Split(":");
    if (h.Length != 3 || !Digits(h[0]) || !Digits(h[1]) || !Digits(h[2])) return 0;
    int month = pos / 3 + 1;
    string target = p[3] + (month < 10 ? "0" : "") + month + p[1] + h[0] + h[1] + h[2];
    // A fixed upper bound of 2100 keeps this search to 32 comparisons on errors only.
    int64 low = 0, high = 4102444800;
    while (low < high) {
        int64 mid = (low + high) / 2;
        if (Time::FormatStringUTC("%Y%m%d%H%M%S", mid) < target) low = mid + 1;
        else high = mid;
    }
    if (Time::FormatStringUTC("%Y%m%d%H%M%S", low) != target) return 0;
    return low;
}

void DelayRetry(uint count) {
    failures = count > 4 ? 4 : count;
    int baseSeconds = failures == 1 ? 300 : failures == 2 ? 900 : failures == 3 ? 1800 : 3600;
    nextTry = Time::Stamp + baseSeconds + Math::Rand(0, baseSeconds / 5);
    if (retryUntil > nextTry) nextTry = retryUntil;
    SaveState();
}

Net::HttpRequest@ Fetch(string url, uint token) {
    if (!enabled || token != generation) return null;
    auto req = Net::HttpGet(url);
    if (req is null) return null;
    uint64 start = Time::Now;
    while (!req.Finished()) {
        if (token != generation || Time::Now - start > 12000) {
            req.Cancel();
            return null;
        }
        yield();
    }
    if (token != generation) return null;
    if (req.ResponseCode() != 200) {
        if(req.ResponseCode()==429 || req.ResponseCode()>=500) stopBatch=true;
        try {
            int64 limit = RetryDeadline(req.ResponseHeader("Retry-After"));
            if (limit > retryUntil) {
                retryUntil=limit;
                if(limit>nextTry)nextTry=limit;
                if(limit>imagePause)imagePause=limit;
                SaveState();
            }
        } catch { }
        return null;
    }
    return req;
}

bool WithinDay(int64 stamp) {
    int64 now = Time::Stamp;
    return stamp > 0 && now >= stamp && now - stamp < 86400;
}


// Feed order is not guaranteed. Use canonical UTC publication times, never updated.
class Upload {
    string id,title,when,env,caption,prior,delta;
    UI::Texture@ texture;
}
Upload@[] pool;
bool stopBatch=false,batchStarted=false;
[Setting hidden]
int64 imagePause=0;
string Environment(string titleId) {
    if(titleId=="TMLagoon@nadeo")return "Lagoon";
    if(titleId=="TMValley@nadeo")return "Valley";
    if(titleId=="TMStadium@nadeo")return "Stadium";
    if(titleId=="TMCanyon@nadeo")return "Canyon";
    return "";
}
// Only a regular campaign caption accepted by the Turbo parser may use this table.
string CampaignEnvironment(string track){
    if(track.Length!=4 || !track.StartsWith("#") || !Digits(track.SubStr(1)))return "";
    uint number=Text::ParseUInt(track.SubStr(1));
    if(number<1 || number>200)return "";
    uint within=(number-1)%40;
    if(within<10)return "Canyon";
    if(within<20)return "Valley";
    if(within<30)return "Lagoon";
    return "Stadium";
}
string Published(string s){
    if(s.Length==25 && s.EndsWith("+00:00"))s=s.SubStr(0,19)+"Z";
    if(s.Length!=20 || !s.EndsWith("Z") || s.SubStr(4,1)!="-" || s.SubStr(7,1)!="-" ||
       s.SubStr(10,1)!="T" || s.SubStr(13,1)!=":" || s.SubStr(16,1)!=":")return "";
    string y=s.SubStr(0,4),m=s.SubStr(5,2),d=s.SubStr(8,2),h=s.SubStr(11,2),n=s.SubStr(14,2),sec=s.SubStr(17,2);
    if(!Digits(y+m+d+h+n+sec) || y<"2005" || m<"01" || m>"12" || d<"01" ||
       h>"23" || n>"59" || sec>"59" || s>Time::FormatStringUTC("%Y-%m-%dT%H:%M:%SZ",Time::Stamp))return "";
    int maxDay=31;
    if(m=="02")maxDay=Text::ParseUInt(y)%4==0?29:28;
    if(m=="04" || m=="06" || m=="09" || m=="11")maxDay=30;
    return Text::ParseUInt(d)>maxDay?"":s;
}
// UTC publication day of the upload. No inference about the date of the run.
string UploadDay(string stamp){
    string iso=Published(stamp);
    if(iso=="")return "";
    auto months="Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".Split(" ");
    uint month=Text::ParseUInt(iso.SubStr(5,2));
    return months[month-1]+" "+Text::ParseUInt(iso.SubStr(8,2));
}
// Optional, local to one verified feed entry. Do not infer from upload order.
int64 Millis(string value){
    if(value.Length>9 || !RaceTime(value))return 0;
    auto fields=value.Split(".");
    auto clock=fields[0].Split(":");
    int64 minutes=clock.Length==2?Text::ParseInt64(clock[0]):0;
    return (minutes*60+Text::ParseInt64(clock[clock.Length-1]))*1000+Text::ParseInt64(fields[1]);
}
string Improvement(string current,string prior){
    int64 actual=Millis(current);
    int64 gap=Millis(prior)-actual;
    if(actual<=0 || gap<=0)return "";
    string digits=""+gap;
    while(digits.Length<4)digits="0"+digits;
    uint dot=digits.Length-3;
    return "-"+digits.SubStr(0,dot)+"."+digits.SubStr(dot);
}
void Insert(Upload@[] &inout list,string id,string title,string date,string prior=""){
    string stamp=Published(date);
    if(!ValidId(id) || stamp=="" || title.Contains("<") || title.Contains(">") || title.Contains("|") || title.Contains("\n") ||
       title.Contains("\r") || Caption(title)=="" || Driver(title)=="")return;
    Upload item;
    item.id=id;item.title=title;item.when=stamp;item.caption=Caption(title);
    item.delta=Improvement(item.caption.Split("   /   ")[1],prior);
    item.prior=item.delta==""?"":prior;
#if TURBO
    item.env=CampaignEnvironment(item.caption.Split("   /   ")[0]);
#else
    item.env=title.Split(" ")[1];
#endif
    for(uint i=0;i<list.Length;i++)if(list[i].id==id)return;
    uint pos=0;
    while(pos<list.Length && list[pos].when>=stamp)pos++;
    list.InsertAt(pos,item);
}
// Select only from already validated images. Navigation cannot trigger a plugin GET.
Upload@ Pick(string environment,uint index){
    for(int pass=0;pass<2;pass++){
        for(uint j=0;j<pool.Length;j++){
            bool local=environment!="" && pool[j].env==environment;
            if(local!=(pass==0))continue;
            if(index==0)return pool[j];
            index--;
        }
    }
    return null;
}
UI::Texture@ Existing(string id){
    for(uint j=0;j<pool.Length;j++)if(pool[j].id==id)return pool[j].texture;
    return null;
}
uint activeUpload=0;
void SelectUpload(uint index){
    auto u=pool[index];
    activeUpload=index;
    @photo=u.texture;
    videoId=u.id;driver=Driver(u.title);uploadDay=UploadDay(u.when);
    improvement=u.delta;record=u.caption;
}
bool LoadBatch(Upload@[] &inout list,int64 stamp,uint token,bool cached){
    if(!WithinDay(stamp) || list.Length==0)return false;
    batchStarted=true;
    Upload@[] ready;
    uint attempts=0;
    string saved=Channel+"|"+stamp;
    for(uint i=0;i<list.Length;i++){
        if(!enabled || token!=generation || !WithinDay(stamp))return false;
        auto u=list[i];
#if TURBO
        if(ready.Length>=3 || attempts>=3)break;
#else
        uint count=0;
        for(uint j=0;j<ready.Length;j++)if(ready[j].env==u.env)count++;
        if(count>=3)continue;
#endif
        @u.texture=Existing(u.id);
        if(u.texture is null){
            if(stopBatch || retryUntil>Time::Stamp || attempts>=12)continue;
            if(attempts>0)sleep(650);
            if(!enabled || token!=generation)return false;
            attempts++;
            auto jpg=Fetch("https://i.ytimg.com/vi/"+u.id+"/mqdefault.jpg",token);
            if(!enabled || token!=generation)return false;
            if(jpg is null){stopBatch=true;continue;}
            auto bytes=jpg.Buffer();
            if(bytes is null || bytes.GetSize()<512 || bytes.GetSize()>262144)continue;
            try{@u.texture=UI::LoadTexture(bytes);}catch{continue;}
        }
        if(u.texture is null || u.texture.GetSize().x!=320 || u.texture.GetSize().y!=180)continue;
        ready.InsertLast(u);
        saved+="|"+u.id+"|"+u.when+(u.prior==""?"":"~"+u.prior)+"|"+u.title;
    }
    if(ready.Length==0 || token!=generation || !enabled || !WithinDay(stamp))return false;
    bool same=pool.Length==ready.Length;
    for(uint i=0;same && i<ready.Length;i++)
        same=pool[i].id==ready[i].id && pool[i].title==ready[i].title && pool[i].when==ready[i].when && pool[i].prior==ready[i].prior;
    if(stopBatch)return false;
    if(!same){Disarm();DropNative();}
    pool=ready;
    if(!same || photo is null)SelectUpload(0);
    verifiedAt=stamp;cachedWR=cached;
    if(!cached)SavedUpload=saved;
    return true;
}
bool RestoreSaved(uint token){
    if(pool.Length>0 && WithinDay(verifiedAt)){cachedWR=true;return true;}
    // Both Poll paths check the deadline before reserving this attempt.
    if(SavedUpload.Length>4096)return false;
    auto parts=SavedUpload.Split("|");
    if(parts.Length<5 || parts.Length>38 || (parts.Length-2)%3!=0 || parts[0]!=Channel ||
       parts[1].Length!=10 || !Digits(parts[1]))return false;
    int64 stamp=Text::ParseInt64(parts[1]);
    if(!WithinDay(stamp))return false;
    Upload@[] list;
    for(uint i=2;i+2<parts.Length;i+=3){
        auto stampParts=parts[i+1].Split("~");
        if(stampParts.Length<1 || stampParts.Length>2 || stampParts[0]>Time::FormatStringUTC("%Y-%m-%dT%H:%M:%SZ",stamp))return false;
        uint before=list.Length;
        Insert(list,parts[i],parts[i+2],stampParts[0],stampParts.Length==2?stampParts[1]:"");
        if(list.Length!=before+1 || list[before].id!=parts[i] || (stampParts.Length==2 && (stampParts[1]=="" || list[before].prior!=stampParts[1])))return false;
    }
#if TURBO
    if(list.Length>3)return false;
#endif
    return LoadBatch(list,stamp,token,true);
}
// NF1 contains only validated metadata. Never let a client download renew its age.
bool AcceptSnapshot(string body,uint token){
    if(body.Length==0 || body.Length>4096)return false;
    auto lines=body.Split("\n");
    if(lines.Length<2 || lines.Length>13)return false;
    auto head=lines[0].Split("|");
    if(head.Length!=4 || head[0]!="NF1" || head[1]!=Channel ||
       head[2].Length!=10 || !Digits(head[2]) || head[3].Length>2 ||
       !Digits(head[3]) || Text::ParseUInt(head[3])!=lines.Length-1)return false;
    int64 stamp=Text::ParseInt64(head[2]);
    if(!WithinDay(stamp) || stamp<verifiedAt)return false;
    auto priorSave=SavedUpload.Split("|");
    if(priorSave.Length>=5 && priorSave[0]==Channel && priorSave[1].Length==10 && Digits(priorSave[1])){
        int64 savedAt=Text::ParseInt64(priorSave[1]);
        if(WithinDay(savedAt) && stamp<savedAt)return false;
    }
#if TURBO
    if(lines.Length>4)return false;
#endif
    Upload@[] list;
    string limit=Time::FormatStringUTC("%Y-%m-%dT%H:%M:%SZ",stamp);
    for(uint i=1;i<lines.Length;i++){
        auto row=lines[i].Split("|");
        if(row.Length!=4 || row[1].Length!=20 || row[1]>limit || row[2]=="")return false;
        string prior=row[2]=="-"?"":row[2];
        Insert(list,row[0],row[3],row[1],prior);
        if(list.Length!=i || list[i-1].id!=row[0] || list[i-1].prior!=prior ||
           Millis(list[i-1].caption.Split("   /   ")[1])<=0)return false;
        uint count=0;
        for(uint j=0;j<i;j++)if(list[j].env==list[i-1].env)count++;
        if(count>3)return false;
    }
    return LoadBatch(list,stamp,token,false);
}
bool Refresh(uint token){
    auto feed=Fetch(Snapshot,token);
    if(feed is null){
        // A Pages outage must not block a previously verified, unexpired thumbnail
        // on the separate CDN. Respect explicit cooldowns from either host.
        if(retryUntil<=Time::Stamp && !batchStarted)stopBatch=false;
        return false;
    }
    return AcceptSnapshot(feed.String(),token);
}
void ClearUpload() {
    Disarm();
    pool.Resize(0);
    @photo = null;
    record = "";
    driver = "";
    videoId = "";
    verifiedAt = 0;
    cachedWR = false;
}


// Keep a warm cache across opt-out within a session. No requests while disabled.
void PauseBoard(){
    Disarm();DropNative();
    if(!WithinDay(verifiedAt))ClearUpload();
}
void Poll(){
    if(!enabled || failed)return;
    if(!scheduleRead)ReadSchedule();
    if(photo !is null && !WithinDay(verifiedAt)){ClearUpload();SavedUpload="";}
    uint token=generation;
    bool resume=resumePending || !resumeChecked;
    resumeChecked=true;resumePending=false;
    stopBatch=false;batchStarted=false;retryUntil=0;
    if(Time::Stamp<nextTry){
        if(resume && photo is null && SavedUpload!="" && Time::Stamp>=imagePause){
            imagePause=Time::Stamp+300;
            SaveState();
            try{RestoreSaved(token);}catch{stopBatch=true;}
            if(token!=generation || !enabled)return;
            if(retryUntil>nextTry)nextTry=retryUntil;
            if(retryUntil>imagePause)imagePause=retryUntil;
            if(photo !is null && !stopBatch)imagePause=0;
            SaveState();
        }
        return;
    }
    DelayRetry(failures+1);
    bool ok=false;
    try{ok=Refresh(token);}catch{ok=false;}
    if(token!=generation || !enabled)return;
    if(ok && !stopBatch){
        failures=0;imagePause=0;
        nextTry=Time::Stamp+3600+Math::Rand(0,300);
    }else{
        if(!ok && pool.Length>0)cachedWR=true;
        if(!ok && !stopBatch && pool.Length==0 && SavedUpload!="" && Time::Stamp>=imagePause && retryUntil<=Time::Stamp){
            imagePause=Time::Stamp+300;
            SaveState();
            // A failed feed can use the separate thumbnail host, once per saved ID.
            if(!batchStarted && !stopBatch){
                stopBatch=false;
                try{RestoreSaved(token);}catch{stopBatch=true;}
                if(token!=generation || !enabled)return;
            }
        }
        if(stopBatch && imagePause<nextTry)imagePause=nextTry;
    }
    if(retryUntil>nextTry)nextTry=retryUntil;
    if(retryUntil>imagePause)imagePause=retryUntil;
    SaveState();
}
// Invalidate work and restore the game without saving an unintended opt-out.
void SavePreference(){try{Meta::SaveSettings();}catch{}}
void StopBoard(){
    generation++;
    PauseBoard();
}
void Main() {
    // No menu-open, draw, focus or hover handler calls the network.
    while (true) {
        sleep(1000);
        if (!enabled || failed) continue;
#if MP4
        if (!InMenu() && !StationPlay(cast<CGameManiaPlanet>(GetApp()))) continue;
#else
        if (!InMenu()) continue;
#endif
        if (resumeChecked && !resumePending && Time::Now < lastPoll + 60000) continue;
        lastPoll = Time::Now;
        Poll();
    }
}

[SettingsTab name="NewsFlash"]
void ShowcaseDiagnostics(){
    if(verifiedAt<=0 || photo is null){UI::Text("No validated thumbnail loaded");return;}
    UI::Text(cachedWR ? "Source: local snapshot" : "Source: shared snapshot");
    UI::Text("Publisher verified (Unix seconds): "+verifiedAt);
#if MP4
    if(owner=="TMLagoon@nadeo")UI::Text("Lagoon first row: "+lagoonFirst);
#endif
}

