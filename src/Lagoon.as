#if MP4
// Station activity and frame identity must be checked before touching title data.
// Four measured official Home variants. No traversal of station apps.
bool InMenu(){
 auto a=cast<CGameManiaPlanet>(GetApp());
 if(a is null || a.Editor !is null || a.CurrentPlayground !is null || a.MenuManager is null)return false;
 auto m=a.MenuManager;
 auto stations=m.MenuManiaPlanet_MenuStations;
 if(stations is null || stations.IsActive || m.Menus is null ||
    m.Menus.CurrentFrame is null || m.Menus.CurrentFrame.IdName!="FrameMenuCustom")return false;
 return a.LoadedManiaTitle !is null && Environment(a.LoadedManiaTitle.TitleId)!="";
}
bool OldPromotion(string label){
 string s=label.Trim().ToUpper();
 if(Text::StripFormatCodes(s)=="15 YEARS OF SMURFEN.NET CANYON ENDURANCE EVENT")return true;
 return s=="TRACKMANIA IS NOW AVAILABLE ON CONSOLES AND ON CLOUD PLATFORM" ||
        s=="TM2 ISLAND CUP - NOVEMBER 19TH 2022" ||
        s=="TRACKMANIA® UNVEILS ITS CONSOLE AND CLOUD VERSIONS LAUNCHING IN 2023";
}
CGameManialinkPage@ Home(){
 auto a=cast<CGameManiaPlanet>(GetApp());
 if(a is null || a.MenuManager is null || a.Editor !is null || a.CurrentPlayground !is null)return null;
 auto app=a.MenuManager.MenuCustom_CurrentManiaApp;
 if(app is null || app.UILayers.Length<=36)return null;
 string mask="";
 for(uint i=0;i<app.UILayers.Length;i++){
    auto l=app.UILayers[i];
    if(l is null || Ours(l,i))continue;
    if(l.IsVisible)mask+="/"+i;
    if(l.AnimInProgress)return null;
 }
 if(mask!="/0/1/11/19/36/37" && mask!="/0/1/11/19/24/36/37")return null;
 return app.UILayers[36].LocalPage;
}


// Keep no native control handles across frames or title changes. Reacquire the same
// page path each frame. Only restore a row with our exact title and image.
string lagoonFirst="Waiting for Lagoon Home";
class Slot {
 string original,url,replacement,line;
 uint64 since=0,last=0,started=0;
 bool owned=false;
 void Forget(){
    original="";url="";replacement="";line="";since=0;last=0;started=0;owned=false;
 }
 void Restore(CGameManialinkFrame@ f){
    if(owned && f !is null && f.Controls.Length==4){
       auto q=cast<CGameManialinkQuad>(f.Controls[0]);
       auto img=cast<CGameManialinkQuad>(f.Controls[1]);
       auto label=cast<CGameManialinkLabel>(f.Controls[3]);
       auto badge=f.Controls[2];
       if(q !is null && img !is null && label !is null && badge !is null && badge.ControlId=="Quad_NewImg" &&
          q.ControlId=="Quad_News" &&
          img.ControlId=="Quad_NewsImg" && label.ControlId=="Label_New"){
          if(replacement==""){
             if(!f.Visible && label.Value==original && img.ImageUrl==url)f.Show();
          }else{
             // Neither an unrelated hidden control nor recycled content belongs to us.
             // The title may restore both original strings but leave our opacity and input state.
             // Require both ownership markers and the exact saved pair. Never show a recycled link.
             bool resetPair=!q.Visible && label.Opacity==0 && label.Value==original && img.ImageUrl==url &&
                original!="" && url!="" && line!="" && OldPromotion(original);
             bool mine=img.ImageUrl==replacement || label.Value==line || resetPair;
             if(mine){
                if(img.ImageUrl==replacement)img.ChangeImageUrl(url);
                if((label.Value==line || label.Value==original) && label.Opacity==0)label.Opacity=1;
                if(label.Value==line)label.SetText(original);
                if(!q.Visible && img.ImageUrl==url && label.Value==original)q.Show();
             }
          }
       }
    }
    Forget();
 }
 bool Check(CGameManialinkFrame@ f,int slot,Upload@ chosen){
    bool trace=slot==0 && owner=="TMLagoon@nadeo";
    if(trace)lagoonFirst="Frame missing or focused";
    if(f is null || f.Controls.Length!=4 || f.IsFocused)return false;
    auto q=cast<CGameManialinkQuad>(f.Controls[0]);
    auto img=cast<CGameManialinkQuad>(f.Controls[1]);
    auto badge=f.Controls[2];
    auto label=cast<CGameManialinkLabel>(f.Controls[3]);
    float y=-12.8f-16.1f*slot;
    if(trace)lagoonFirst="Control identity";
    if(q is null || img is null || badge is null || label is null ||
       q.ControlId!="Quad_News" || img.ControlId!="Quad_NewsImg" ||
       badge.ControlId!="Quad_NewImg" || label.ControlId!="Label_New")return false;
    if(trace)lagoonFirst="Focused control";
    if(q.IsFocused || img.IsFocused || badge.IsFocused || label.IsFocused)return false;
    if(trace)lagoonFirst="Image or label unavailable";
    if(!img.Visible || !label.Visible ||
       img.ImageUrl=="" || img.ImageUrlFocus!="")return false;
    if(trace)lagoonFirst="Geometry";
    if(Math::Abs(q.AbsolutePosition_V3.x-160)>0.1f || Math::Abs(q.AbsolutePosition_V3.y-y)>0.1f ||
       Math::Abs(q.Size.x-84)>0.1f || Math::Abs(q.Size.y-15.7f)>0.1f ||
       Math::Abs(img.AbsolutePosition_V3.x-76)>0.1f || Math::Abs(img.AbsolutePosition_V3.y-y)>0.1f ||
       Math::Abs(img.Size.x-33.5f)>0.1f || Math::Abs(img.Size.y-15.7f)>0.1f ||
       Math::Abs(label.AbsolutePosition_V3.x-108.6f)>0.1f || Math::Abs(label.AbsolutePosition_V3.y-y-0.2f)>0.1f)return false;

    string wanted=chosen is null?"":"https://i.ytimg.com/vi/"+chosen.id+"/mqdefault.jpg";
    if(trace)lagoonFirst="Transition or ownership change";
    if(last!=0 && Time::Now-last>200)return false;
    last=Time::Now;
    if(owned){
       if(replacement!=wanted)return false;
       if(wanted=="")return !f.Visible && original==label.Value && url==img.ImageUrl;
       if(img.DownloadInProgress && Time::Now-started>8000){failed=true;return false;}
       if(!f.Visible || q.Visible || img.ImageUrl!=replacement || label.Value!=line || label.Opacity!=0)return false;
       if(img.DownloadInProgress || Time::Now-started<350)return true;
       bool ok=NativeCaption(slot,chosen.id,line,label,true);
       if(trace)lagoonFirst=ok?"Active":"Caption or ID mismatch";
       return ok;
    }
    if(trace)lagoonFirst="Hidden stock control or image pending";
    if(!q.Visible || !f.Visible || img.DownloadInProgress || !OldPromotion(label.Value))return false;
    if(trace)lagoonFirst="Stabilizing";
    if(since==0 || url!=img.ImageUrl || original!=label.Value){
       url=img.ImageUrl;original=label.Value;since=Time::Now;
    }
    if(Time::Now-since<500)return true;
    replacement=wanted;started=Time::Now;
    if(chosen is null){
       owned=true;f.Hide();return !f.Visible;
    }
    if(trace)lagoonFirst="Caption fit or binding";
    auto parts=chosen.caption.Split("   /   ");
    if(parts.Length!=2)return false;
    // Measure once on adoption. Retain exact time even at narrower native widths.
    float width=label.Size.x-1;
    if(width<=0)return false;
    string first=parts[0]+" • "+parts[1];
    if(label.ComputeWidth(first)>width)first=parts[0].Split(" ")[1]+" • "+parts[1];
    if(label.ComputeWidth(first)>width || label.ComputeWidth(first)<=0)return false;
    if(chosen.delta!=""){
       string detail=first+" ("+chosen.delta+")";
       if(label.ComputeWidth(detail)<=width)first=detail;
    }
    string name=Driver(chosen.title);
    string day=UploadDay(chosen.when);
    string by=name==""?"":"By "+name;
    string suffix=day==""?"":" • "+day;
    // Avoid splitting UTF-8 code points. Keep full Unicode names whenever they fit.
    if(by!="" && label.ComputeWidth(by+suffix)>width){
       bool ascii=true;
       for(int j=0;j<name.Length;j++)if(name[j]>=128)ascii=false;
       by="";
       if(ascii){
          for(int n=int(name.Length)-1;n>=3;n--){
             string shortBy="By "+name.SubStr(0,n)+"…";
             if(label.ComputeWidth(shortBy+suffix)<=width){by=shortBy;break;}
          }
       }
    }
    string second=by==""?day:by+suffix;
    string style="$s$fff";
    float boldWidth=label.ComputeWidth("$o"+first);
    if(boldWidth>0 && boldWidth<=width)style="$s$o$fff";
    bool fits=second!="" && label.ComputeWidth(second)<=width;
    line=style+first;
    if(fits)line+="\n$z$s$fff"+second;
    if(label.Opacity!=1 || !NativeCaption(slot,chosen.id,line,label,false))return false;
    owned=true;
    q.Hide();
    if(q.Visible){failed=true;return false;}
    // Write the label first so a rejected URL can still be identified on rollback.
    label.SetText(line);
    if(label.Value!=line){if(label.Value==original && img.ImageUrl==url)q.Show();failed=true;return false;}
    label.Opacity=0;
    img.ChangeImageUrl(wanted);
    if(img.ImageUrl!=wanted || label.Value!=line){failed=true;return false;}
    return true;
 }
}
// Each title has its own scalar-only snapshots. No cross-title restoration.
Slot[] slots(12);
int Bank(string id){
 if(id=="TMLagoon@nadeo")return 0;
 if(id=="TMCanyon@nadeo")return 3;
 if(id=="TMValley@nadeo")return 6;
 if(id=="TMStadium@nadeo")return 9;
 return -1;
}
bool Eligible(string id,int index,string label){
 if(Bank(id)<0 || index<0 || index>2)return false;
 // Match the exact old headline even if fresh items shifted its position.
 return OldPromotion(label);
}
// Count only verified old items. Preserve the native row's location and action index.
// An owned row displays our caption, so use its snapshot until Check validates it.
int homeMask=0;
int HomeRank(int mask,int row){
 if(row<0 || row>2 || (mask & (1 << row))==0)return -1;
 int rank=0;
 for(int j=0;j<row;j++)if((mask & (1 << j))!=0)rank++;
 return rank;
}
bool failed=false;
string owner;
bool pendingRestore=false;
CGameManialinkFrame@ FindRow(CGameManialinkPage@ page,int index){
 if(page is null)return null;
 return cast<CGameManialinkFrame>(page.GetFirstChild("Frame_New"+index));
}
// Never traverse a departing or background menu during teardown. Retain only
// string snapshots until the verified title Home is available again.
void Disarm(){
 if(owner=="")return;
 pendingRestore=true;
 if(!InMenu())return;
 string current=cast<CGameManiaPlanet>(GetApp()).LoadedManiaTitle.TitleId;
 if(current!=owner){owner="";pendingRestore=false;return;}
 int offset=Bank(current);
 if(offset<0)return;
 auto page=Home();
 if(page is null)return;
 for(int i=0;i<3;i++){
    try{slots[offset+i].Restore(FindRow(page,i));}catch{slots[offset+i].Forget();warn("Unable to restore row");}
 }
 pendingRestore=false;owner="";
}
void SetEnabled(bool value){
 if(!value)RestoreStations();
 generation++;enabled=value;failed=false;resumePending=value;PauseBoard();
}
void OnDestroyed(){RestoreStations();StopBoard();}
void OnDisabled(){RestoreStations();StopBoard();}
void RenderMenu(){
 if(UI::MenuItem("NewsFlash","",enabled)){SetEnabled(!enabled);SavePreference();}
}

void RenderBoard(){
 try{
    if(pendingRestore){Disarm();return;}
    if(!enabled || failed)return;
    if(!InMenu()){pendingRestore=owner!="";return;}
    if(photo is null || !WithinDay(verifiedAt)){Disarm();return;}
    auto page=Home();
    if(page is null){pendingRestore=owner!="";return;}
    string id=cast<CGameManiaPlanet>(GetApp()).LoadedManiaTitle.TitleId;
    if(owner!="" && owner!=id){pendingRestore=true;return;}
    int offset=Bank(id);
    if(offset<0)return;
    if(owner==""){
       owner=id;
       for(int j=0;j<3;j++)slots[offset+j].Restore(FindRow(page,j));
    }
    int mask=0;
    for(int k=0;k<3;k++){
       auto row=FindRow(page,k);
       if(row is null || row.Controls.Length!=4)continue;
       auto text=cast<CGameManialinkLabel>(row.Controls[3]);
       if(text is null || text.ControlId!="Label_New")continue;
       string headline=slots[offset+k].owned?slots[offset+k].original:string(text.Value);
       if(Eligible(id,k,headline))mask|=1 << k;
    }
    if(mask!=homeMask){
       Disarm();DropNative();homeMask=mask;return;
    }
    if(mask==0 || !PrepareNative(id))return;
    // Preserve the same rank as the prebound native link when another row is reserved or missing.
    for(int i=0;i<3;i++){
       auto f=FindRow(page,i);
       if(i==0 && id=="TMLagoon@nadeo")lagoonFirst="Unrecognized content or controls";
       if(!slots[offset+i].owned){
          if(f is null || f.Controls.Length!=4){slots[offset+i].Forget();continue;}
          auto label=cast<CGameManialinkLabel>(f.Controls[3]);
          if(label is null || label.ControlId!="Label_New" || !Eligible(id,i,label.Value)){
             slots[offset+i].Forget();continue;
          }
       }
       int rank=HomeRank(homeMask,i);
       if(rank<0 || !slots[offset+i].Check(f,i,Pick(Environment(id),uint(rank))))slots[offset+i].Restore(f);
       if(failed){Disarm();return;}
    }
 }catch{failed=true;pendingRestore=owner!="";}
}
#endif


