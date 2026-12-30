#if MP4
string StationCaption(Upload@ u){
 auto p=u.caption.Split("   /   ");
 if(p.Length!=2)return "";
 string line="$s$o$fff"+p[0]+" • "+p[1];
 if(u.delta!="")line+=" ("+u.delta+")";
 string driver=Driver(u.title), date=UploadDay(u.when);
 string by=driver==""?"":"By "+driver;
 if(date!="")by+=(by==""?"":" • ")+date;
 if(by!="")line+="\n$z$s$fff"+by;
 return line;
}
string StationMarkup(int x,string id,int i){
 string url=Watch(id);
 if(url=="")return "";
 return "<frame pos=\""+x+" 28\">"
   +"<quad pos=\"0 0\" halign=\"center\" valign=\"center\" size=\"64 36\" image=\"https://i.ytimg.com/vi/"+id+"/mqdefault.jpg\"/>"
   +"<quad pos=\"0 -18\" halign=\"center\" size=\"64 12\" bgcolor=\"012d\"/>"
   +"<label id=\"NFStationText"+i+"\" pos=\"0 -24\" halign=\"center\" valign=\"center\" size=\"62 11\" z-index=\"2\" textsize=\"2\" textcolor=\"fff\" maxline=\"2\"/>"
   +"<quad id=\"NFStationLink"+i+"\" pos=\"0 18\" halign=\"center\" size=\"64 48\" z-index=\"3\" bgcolor=\"0001\" url=\""+url+"\"/></frame>";
}
class StationPanel {
 string xml="";
 string identity="";
 void Update(CGameManiaApp@ app,string env,int mask){
    int n=int(app.UILayers.Length);
    if(n!=8 && n!=9)return;
    CGameUILayer@ own;
    if(n==9){
       @own=app.UILayers[8];
       if(own is null || xml=="" || own.ManialinkPage!=xml)return;
    }
    if(!enabled || photo is null || !WithinDay(verifiedAt))mask=0;
    string key=env+"/"+mask;
    int[] pos;
    string[] ids, captions;
    for(int j=0;j<4 && ids.Length<3;j++){
       if((mask&(1<<j))==0)continue;
       auto u=Pick(env,ids.Length);
       if(u is null || !ValidId(u.id) || ids.Find(u.id)>=0)break;
       string caption=StationCaption(u);
       if(caption=="")break;
       pos.InsertLast(-102+68*j);ids.InsertLast(u.id);captions.InsertLast(caption);
       key+="/"+u.id;
    }
    if(own !is null && (ids.Length==0 || key!=identity)){
       own.IsVisible=false;
       app.UILayerDestroy(own);
       xml="";identity="";return;
    }
    if(ids.Length==0)return;
    if(own is null){
       string body="";
       for(int i=0;i<int(ids.Length);i++)
          body+=StationMarkup(mask==15?34*(1-int(ids.Length)+2*i):pos[i],ids[i],i);
       xml="<manialink version=\"3\" id=\"NFStation080"+env+"\">"+body+"</manialink>";
       @own=app.UILayerCreate();
       if(own is null)return;
       own.IsVisible=false;
       own.ManialinkPage=xml;
       identity=key;
       if(app.UILayers.Length!=9 || app.UILayers[8] !is own || own.ManialinkPage!=xml){
          app.UILayerDestroy(own);xml="";identity="";
       }else own.IsVisible=true;
       return;
    }
    if(!own.IsVisible)own.IsVisible=true;
    auto page=own.LocalPage;
    if(page is null)return;
    for(uint i=0;i<ids.Length;i++){
       auto label=cast<CGameManialinkLabel>(page.GetFirstChild("NFStationText"+i));
       if(label is null)continue;
       if(label.Value!=captions[i])label.SetText(captions[i]);
    }
 }
}
StationPanel[] stationPanels(4);
#endif

