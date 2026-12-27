#if TURBO
string previous, applied, observedUrl;
bool ownsSign=false, pendingSign=false;
uint64 stable=0, started=0, sampled=0;
bool failed=false;
bool InMenu(){
 auto a=cast<CGameManiaPlanet>(GetApp());
 return a !is null && a.Editor is null && a.CurrentPlayground is null && a.MenuManager !is null;
}
CGameManialinkPage@ SignPage(){
 if(!InMenu())return null;
 auto m=cast<CGameManiaPlanet>(GetApp()).MenuManager;
 if(m.Menus is null || m.Menus.CurrentFrame is null || m.Menus.CurrentFrame.IdName!="FrameMenuCustom")return null;
 auto app=m.MenuCustom_CurrentManiaApp;
 if(app is null || app.UILayers.Length<=8)return null;
 string mask="";
 for(uint i=0;i<app.UILayers.Length;i++){
    auto layer=app.UILayers[i];
    if(layer is null || Ours(layer,i))continue;
    if(layer.AnimInProgress)return null;
    if(layer.IsVisible)mask+="/"+i;
 }
 if(mask!="/0/1/2/3/6/7/8/10/14/30")return null;
 auto page=app.UILayers[8].LocalPage;
 if(page is null || !app.UILayers[8].IsVisible || app.UILayers[8].AnimInProgress)return null;
 return page;
}
void Disarm(){
 stable=0;sampled=0;observedUrl="";
 if(!ownsSign)return;
 pendingSign=true;
 auto page=SignPage();
 if(page is null)return;
 auto q=cast<CGameManialinkQuad>(page.GetFirstChild("Quad_Ads"));
 auto mouse=cast<CGameManialinkQuad>(page.GetFirstChild("MouseInput_Ads"));
 auto label=page.GetFirstChild("PromptAds");
 if(q is null || mouse is null || label is null)return;
 if(previous!="" && Math::Abs(q.Size.x-132)<0.1f && Math::Abs(q.Size.y-72)<0.1f){
    if(q.ImageUrl==applied){
       q.ChangeImageUrl(previous);
       if(q.ImageUrl!=previous)return;
    }
    if(!StockImage(q.ImageUrl))return;
    if(!label.Visible)label.Show();
    if(!mouse.Visible)mouse.Show();
 }
 previous="";applied="";ownsSign=false;pendingSign=false;
}
void SetEnabled(bool value){
    generation++;
    enabled=value;
    resumePending=value;
    failed=false;
    PauseBoard();
}
void OnDestroyed(){StopBoard();}
void OnDisabled(){StopBoard();}
void RenderMenu(){
    if(UI::MenuItem("NewsFlash", "",enabled)) {SetEnabled(!enabled);SavePreference();}
}
// A tick is a native replacement of our URL, never a render-frame timer.
// Wait out writes during acquisition. Do not arm a previous WR as a stock ad.
bool StockImage(string url){
    return url!="" && !url.StartsWith("https://i.ytimg.com/");
}
uint NextUpload(){
    for(uint step=1;step<pool.Length;step++){
        uint index=(activeUpload+step)%pool.Length;
        if(pool[index].id!=videoId && pool[index].texture !is null && links[index]==pool[index].id)return index;
    }
    return activeUpload;
}
bool Home(){
 if(!enabled || failed || photo is null || !InMenu() || !WithinDay(verifiedAt))return false;
 if(Display::GetHeight()<=0 || UI::GetScale()<=0 ||
    Math::Abs(float(Display::GetWidth())/Display::GetHeight()-16.0f/9.0f)>0.01f)return false;
 auto page=SignPage();
 if(page is null)return false;
 auto q=cast<CGameManialinkQuad>(page.GetFirstChild("Quad_Ads"));
 auto mouse=cast<CGameManialinkQuad>(page.GetFirstChild("MouseInput_Ads"));
 auto arrow=page.GetFirstChild("Quad_ArrowAds");
 auto label=page.GetFirstChild("PromptAds");

 if(q is null || mouse is null || arrow is null || label is null || arrow.Visible || !q.Visible || q.IsFocused || mouse.IsFocused ||
    Math::Abs(mouse.AbsolutePosition_V3.x+70)>0.25f || Math::Abs(mouse.AbsolutePosition_V3.y-q.AbsolutePosition_V3.y-21.6f)>0.25f ||
    q.ImageUrl=="" || Math::Abs(q.Size.x-132)>0.1f || Math::Abs(q.Size.y-72)>0.1f || Math::Abs(q.AbsoluteScale-1)>0.001f || Math::Abs(q.AbsolutePosition_V3.x+69)>0.1f ||
    q.AbsolutePosition_V3.y < -34 || q.AbsolutePosition_V3.y > -20 || Math::Abs(mouse.Size.x-142)>0.1f || Math::Abs(mouse.Size.y-122)>0.1f ||
    Math::Abs(label.AbsolutePosition_V3.y+71.4f)>0.25f)return false;
 if(!PrepareNative("Turbo"))return true;
 if(!Wires(mouse,q,false))return false;
 if(sampled!=0 && Time::Now-sampled>200)return false;
 sampled=Time::Now;
 float unit=Display::GetHeight()/UI::GetScale()/180.0f;
 if(!ownsSign){
    if(!StockImage(q.ImageUrl) || !mouse.Visible || !label.Visible || q.DownloadInProgress)return false;
    if(stable==0 || observedUrl!=q.ImageUrl){stable=Time::Now;observedUrl=q.ImageUrl;}
    if(Time::Now-stable<450)return true;
    previous=q.ImageUrl;
    applied="https://i.ytimg.com/vi/"+videoId+"/mqdefault.jpg";
    mouse.Hide();label.Hide();
    if(mouse.Visible || label.Visible){
        if(!mouse.Visible)mouse.Show();
        if(!label.Visible)label.Show();
        failed=true;return false;
    }
    started=Time::Now;
    ownsSign=true;
    q.ChangeImageUrl(applied);
    if(q.ImageUrl!=applied){
       if(q.ImageUrl==previous){mouse.Show();label.Show();}
       failed=true;return false;
    }
    return true;
 }
 if(applied!="https://i.ytimg.com/vi/"+videoId+"/mqdefault.jpg" || mouse.Visible)return false;
 if(q.ImageUrl!=applied){
    // EndNative hides every link while waiting. No writes on repeated frames.
    if(!StockImage(q.ImageUrl))return false;
    if(label.Visible)label.Hide();
    if(Time::Now-started<1000)return true;
    uint target=NextUpload();
    previous=q.ImageUrl;
    string nextUrl="https://i.ytimg.com/vi/"+pool[target].id+"/mqdefault.jpg";
    started=Time::Now;
    q.ChangeImageUrl(nextUrl);
    if(q.ImageUrl!=nextUrl){
       if(q.ImageUrl==previous){mouse.Show();label.Show();}
       failed=true;return false;
    }
    SelectUpload(target);
    applied=nextUrl;
 }
 if(Time::Now-started>8000 && q.DownloadInProgress){failed=true;return false;}
 if(label.Visible)label.Hide();
 if(mouse.Visible || label.Visible)return false;
 if(!Wires(mouse,q,true))return false;
 if(!q.DownloadInProgress && Time::Now-started>350){
    auto d=UI::GetBackgroundDrawList();
    float mid=Display::GetWidth()/UI::GetScale()*0.5f-69*unit;
    float top=(90-q.AbsolutePosition_V3.y-36)*unit;
    vec2 tl=vec2(mid-59.5f*unit,top),tr=vec2(mid+62*unit,top+17*unit);
    vec2 br=vec2(mid+66*unit,top+72*unit),bl=vec2(mid-66*unit,top+63.5f*unit);
    d.AddQuad(tl,tr,br,bl,vec4(0.03f,0.03f,0.05f,1),2*unit);
    d.AddQuad(tl,tr,br,bl,vec4(0.64f,0.64f,0.61f,1),0.38f*unit);
    DrawHeader(d,mid,top,unit,record,driver,uploadDay,improvement);
 }
 return true;
}
void RenderBoard(){
 try{
    if(pendingSign){Disarm();return;}
    if(!enabled || failed || photo is null)return;
    if(!Home())Disarm();
 }catch{failed=true;pendingSign=ownsSign;}
}
#endif