// Local validation candidate. One native, scriptless layer in the active title.
// No event hooks, remote markup, external-open calls or retained control handles.
string nativeXml="",nativeOwner="";
int nativeIndex=-1;
uint64 nativeWait=0;
bool[] shown(3);
string[] links(3);
string Watch(string id){
    return ValidId(id)?"https://www.youtube.com/watch?v="+id:"";
}
bool Ours(CGameUILayer@ layer,uint index){
    return nativeIndex>=0 && int(index)==nativeIndex && nativeXml!="" &&
        layer !is null && layer.ManialinkPage==nativeXml;
}
CGameManiaAppTitle@ ActiveApp(){
    if(!InMenu())return null;
    return cast<CGameManiaPlanet>(GetApp()).MenuManager.MenuCustom_CurrentManiaApp;
}
CGameUILayer@ OwnLayer(){
    if(nativeIndex<0)return null;
    auto app=ActiveApp();
    if(app is null || int(app.UILayers.Length)<=nativeIndex)return null;
    auto layer=app.UILayers[nativeIndex];
    return Ours(layer,uint(nativeIndex))?layer:null;
}
void DropNative(){
    if(nativeIndex<0)return;
    auto layer=OwnLayer();
    if(layer !is null){
        layer.IsVisible=false;
        ActiveApp().UILayerDestroy(layer);
    }
    nativeIndex=-1;nativeXml="";nativeOwner="";nativeWait=0;
}
string Markup(int row,string id){
    string url=Watch(id);
    if(url=="")return "";
    string box=" id=\"NFHit"+row+"\" hidden=\"1\" url=\""+url+"\"";
#if TURBO
    string wires=row==0?"<quad id=\"NFWires\" hidden=\"1\" size=\"142 122\" halign=\"center\" valign=\"center\"/>":"";
    return wires+"<quad"+box+" size=\"132 72\" halign=\"center\" valign=\"center\" z-index=\"3\" bgcolor=\"0001\"/>";
#else
    string y=row==0?"-12.8":row==1?"-28.9":"-45";
    return "<quad id=\"NFBack"+row+"\" hidden=\"1\" pos=\"105 "+y+"\" valign=\"center\" size=\"55 15.7\" bgcolor=\"012c\"/>"
        +"<label id=\"NFText"+row+"\" hidden=\"1\" pos=\"108.6 "+y+"\" valign=\"center\" size=\"50 15.7\" z-index=\"1\" textcolor=\"fff\" maxline=\"2\"/>"
        +"<quad"+box+" pos=\"76 "+y+"\" valign=\"center\" size=\"84 15.7\" z-index=\"3\" bgcolor=\"0001\"/>";
#endif
}
// All controls start hidden. Bind only a locally validated ID. Never interpolate titles.
bool PrepareNative(string title){
    auto app=ActiveApp();
    if(app is null)return false;
    if(nativeIndex>=0){
        auto layer=OwnLayer();
        if(layer is null || nativeOwner!=title){DropNative();return false;}
        if(layer.LocalPage is null && Time::Now-nativeWait>2500)failed=true;
        return layer.IsVisible && layer.LocalPage !is null;
    }
    string body="";
    for(int i=0;i<3;i++){
        links[i]="";
#if TURBO
        if(uint(i)<pool.Length)links[i]=pool[i].id;
#else
        int rank=HomeRank(homeMask,i);
        if(rank>=0){
            auto u=Pick(Environment(title),uint(rank));
            if(u !is null)links[i]=u.id;
        }
#endif
        body+=Markup(i,links[i]);
    }
    if(body=="")return false;
    nativeOwner=title;
    nativeXml="<manialink version=\"3\" id=\"NewsFlashLocal070\">"+body+"</manialink>";
    auto l=app.UILayerCreate();
    if(l is null){failed=true;return false;}
    l.IsVisible=false;
    l.ManialinkPage=nativeXml;
    for(uint i=0;i<app.UILayers.Length;i++)if(app.UILayers[i] is l){nativeIndex=int(i);break;}
    if(nativeIndex<0 || l.ManialinkPage!=nativeXml){
        app.UILayerDestroy(l);nativeIndex=-1;failed=true;return false;
    }
    nativeWait=Time::Now;
    l.IsVisible=true;
    return false;
}
void BeginNative(){
    for(int i=0;i<3;i++)shown[i]=false;
}
void EndNative(){
    if(nativeIndex<0)return;
    auto layer=OwnLayer();
    if(layer is null)return;
    if(failed || !enabled || photo is null || !WithinDay(verifiedAt)){DropNative();return;}
#if TURBO
    if(SignPage() is null){DropNative();return;}
#else
    if(Home() is null){DropNative();return;}
#endif
    auto p=layer.LocalPage;
    if(p is null)return;
    for(int i=0;i<3;i++){
        if(links[i]=="" || shown[i])continue;
        auto hit=p.GetFirstChild("NFHit"+i);
        if(hit !is null && hit.Visible)hit.Hide();
#if TURBO
        auto art=p.GetFirstChild("NFWires");
        if(!shown[0] && !shown[1] && !shown[2] && art !is null && art.Visible)art.Hide();
#else
        auto back=p.GetFirstChild("NFBack"+i);
        auto label=p.GetFirstChild("NFText"+i);
        if(back !is null && back.Visible)back.Hide();
        if(label !is null && label.Visible)label.Hide();
#endif
    }
}
#if TURBO
// Only mirror visual properties onto the scriptless quad. The stock action
// stays hidden. Missing artwork falls back to the 0.6.6 billboard.
void SyncWireArt(CGameManialinkQuad@ art,CGameManialinkQuad@ mouse){
    if(art is null)return;
    try{
        bool ready=false;
        if(mouse.Image !is null){
            if(art.Image !is mouse.Image){@art.Image=mouse.Image;}
            ready=art.Image is mouse.Image;
        }else if(mouse.ImageUrl!="" && mouse.ImageUrl.Length<256 && !mouse.ImageUrl.Contains("..") && !mouse.ImageUrl.Contains("?") &&
            (mouse.ImageUrl.ToLower().StartsWith("file://media/") || mouse.ImageUrl.ToLower().StartsWith("file://gamedata/") ||
             mouse.ImageUrl.ToLower().StartsWith("file://menu/") || (!mouse.ImageUrl.Contains(":") && !mouse.ImageUrl.StartsWith("/") && !mouse.ImageUrl.Contains("\\")))){
            if(art.ImageUrl!=mouse.ImageUrl)art.ChangeImageUrl(mouse.ImageUrl);
            ready=art.ImageUrl==mouse.ImageUrl && !art.DownloadInProgress;
        }else if(mouse.Style!="" && mouse.Substyle!="" && art.Image is null){
            if(art.Style!=mouse.Style)art.Style=mouse.Style;
            if(art.Substyle!=mouse.Substyle)art.Substyle=mouse.Substyle;
            ready=art.Style==mouse.Style && art.Substyle==mouse.Substyle;
        }
        if(ready){
            art.RelativePosition_V3=mouse.AbsolutePosition_V3;
            if(!art.Visible)art.Show();
        }else if(art.Visible)art.Hide();
    }catch{if(art.Visible)art.Hide();}
}
bool Wires(CGameManialinkQuad@ mouse,CGameManialinkQuad@ sign,bool activate){
    auto layer=OwnLayer();
    if(layer is null || layer.LocalPage is null || activeUpload>=3 || links[activeUpload]!=videoId)return false;
    auto p=layer.LocalPage;
    auto hit=cast<CGameManialinkQuad>(p.GetFirstChild("NFHit"+activeUpload));
    if(hit is null)return false;
    if(!activate)return true;
    if(mouse.Visible || sign.ImageUrl!=applied)return false;
    hit.RelativePosition_V3=sign.AbsolutePosition_V3;
    SyncWireArt(cast<CGameManialinkQuad>(p.GetFirstChild("NFWires")),mouse);
    if(!sign.DownloadInProgress && Time::Now-started>350){
        if(!hit.Visible)hit.Show();
    }else if(hit.Visible)hit.Hide();
    shown[activeUpload]=true;
    return true;
}
#else
bool NativeCaption(int i,string id,string line,CGameManialinkLabel@ source,bool activate){
    auto layer=OwnLayer();
    if(layer is null || layer.LocalPage is null || links[i]!=id || line=="")return false;
    auto page=layer.LocalPage;
    auto label=cast<CGameManialinkLabel>(page.GetFirstChild("NFText"+i));
    auto back=cast<CGameManialinkQuad>(page.GetFirstChild("NFBack"+i));
    auto hit=cast<CGameManialinkQuad>(page.GetFirstChild("NFHit"+i));
    if(label is null || back is null || hit is null)return false;
    if(label.Value!=line){
        label.TextFont=source.TextFont;
        label.TextSizeReal=source.TextSizeReal;
        label.SetText(line);
    }
    if(label.Value!=line)return false;
    if(!activate)return true;
    if(!back.Visible)back.Show();
    if(!label.Visible)label.Show();
    if(!hit.Visible)hit.Show();
    shown[i]=true;
    return back.Visible && label.Visible && hit.Visible;
}
#endif
void Render(){
#if MP4
    StationUpdate(!enabled);
#endif
    try{BeginNative();RenderBoard();EndNative();}
    catch{failed=true;try{DropNative();Disarm();}catch{}}
}
