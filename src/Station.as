#if MP4
// Station cards belong to the title, not to the generic menu focus manager.
// Store only scalar state. Reacquire the controls on each settled Play sample.
uint StationMedia(string url){
 if(url.Length==0 || url.Length>2048)return 0;
 uint h=5381;
 for(int i=0;i<url.Length;i++)h=h*33+url[i];
 return h;
}
bool OldStationMedia(string env,uint code){
 // Image URL fingerprints observed with the corresponding headline in the official packs.
 if(code==1731225370 || code==585723401 || code==2261645603)return true;
 if(env=="Canyon" && code==2089004112)return true; // New Monthly: Pyramid
 if((env=="Valley" || env=="Lagoon") && code==409825518)return true; // TM One Speed Platform
 if(env=="Stadium" && code==359969986)return true; // NASCAR Racing League 2022
 if(env=="Canyon" && code==983865478)return true; // Smurfen.net, June 2023
 return false;
}
class StationState {
 int hidden=0, moved=0;
 int readyMask=0; bool stripHidden=false, labelHidden=false;
 string seen="";
 float[] before(4), after(4);
 bool Changed(){return hidden!=0 || moved!=0 || stripHidden || labelHidden;}
 void Restore(CGameManialinkFrame@ strip,CGameManialinkFrame@ cards,CGameManialinkLabel@ label){
    for(int i=0;i<4;i++){
       auto f=cards.Controls[i];
       int bit=1<<i;
       if((moved&bit)!=0 && Math::Abs(f.RelativePosition_V3.x-after[i])<0.1f)
          f.RelativePosition_V3=vec2(before[i],f.RelativePosition_V3.y);
       if((hidden&bit)!=0 && !f.Visible)f.Show();
    }
    if(labelHidden && !label.Visible)label.Show();
    if(stripHidden && !strip.Visible)strip.Show();
    hidden=0;moved=0;stripHidden=false;labelHidden=false;seen="";
 }
 void Inspect(CGameManialinkPage@ page,string env,bool restore){
    readyMask=0;
    auto strip=cast<CGameManialinkFrame>(page.GetFirstChild("Frame_News"));
    if(strip is null || strip.Controls.Length<2)return;
    auto cards=cast<CGameManialinkFrame>(strip.Controls[0]);
    auto label=cast<CGameManialinkLabel>(strip.GetFirstChild("News_Headline"));
    if(cards is null || cards.Parent !is strip || cards.Controls.Length!=4 || label is null)return;
    int mask=0, active=-1, remaining=0;
    string signature=env;
    bool complete=cards.Visible;
    for(int j=0;j<4;j++){
       int bit=1<<j;
       auto f=cast<CGameManialinkFrame>(cards.Controls[j]);
       if(f is null || f.Parent !is cards || f.Controls.Length!=3)return;
       auto q=cast<CGameManialinkQuad>(f.Controls[1]);
       if(q is null || q.ControlId!="Card_Media" || q.Parent !is f || f.Controls[0] is null || f.Controls[2] is null ||
          f.Controls[0].Parent !is f || f.Controls[2].Parent !is f)return;
       float dx=(moved&bit)!=0?after[j]-before[j]:0.0f;
       if(!q.Visible || (!f.Visible && (hidden&bit)==0) ||
          Math::Abs(q.AbsolutePosition_V3.x-(-102+68*j+dx))>0.2f || Math::Abs(q.AbsolutePosition_V3.y-28)>0.1f ||
          Math::Abs(q.Size.x-64)>0.1f || Math::Abs(q.Size.y-36)>0.1f)complete=false;
       uint code=StationMedia(q.ImageUrl);
       if(code==0)complete=false;
       signature+="/"+code;
       if(OldStationMedia(env,code))mask|=bit;
       else remaining++;
       if(f.Controls[2].Visible)active=j;
    }
    if(restore || !complete || signature!=seen || mask==0){
       if(Changed())Restore(strip,cards,label);
       seen=restore || !complete?"":signature;
       return;
    }
    if(!strip.Visible && !stripHidden)return;
    readyMask=mask;
    if(mask==15){
       if(strip.Visible){strip.Hide();stripHidden=true;}
       return;
    }
    // Hide the whole stale card including its hit area. Move surviving frames,
    // never their media alone, so focus and activation remain with the artwork.
    int rank=0;
    for(int j=0;j<4;j++){
       int bit=1<<j;
       auto f=cards.Controls[j];
       if((mask&bit)!=0 && f.Visible){f.Hide();hidden|=bit;}
    }
    for(int j=0;j<4;j++){
       int bit=1<<j;
       if((mask&bit)!=0)continue;
       auto f=cards.Controls[j];
       float shift=0; // Keep unknown cards in native slots alongside WRs.
       rank++;
       if((moved&bit)!=0 || Math::Abs(shift)<0.1f)continue;
       before[j]=f.RelativePosition_V3.x;
       after[j]=before[j]+shift;
       moved|=bit;
       f.RelativePosition_V3=vec2(after[j],f.RelativePosition_V3.y);
    }
    if(active>=0 && (mask&(1<<active))!=0){
       if(label.Visible){label.Hide();labelHidden=true;}
    }else if(labelHidden && active>=0){
       label.Show();labelHidden=false;
    }
 }
}
StationState[] stationState(4);
uint64 stationPoll=0;
bool stationFault=false;
bool StationPlay(CGameManiaPlanet@ a){
 if(a is null || a.Editor !is null || a.CurrentPlayground !is null || a.MenuManager is null)return false;
 auto m=a.MenuManager.MenuManiaPlanet_MenuStations;
 auto api=a.ManiaPlanetScriptAPI;
 return m !is null && m.IsActive && !m.IsEditingStations && api !is null &&
    api.ActiveContext_MenuStationsDisplayed && int(api.ActiveContext_MenuStationsPage)==1 &&
    !api.ActiveContext_ClassicDialogDisplayed && !api.ActiveContext_ManialinkBrowserDisplayed;
}
void RestoreStations(){stationPoll=0;StationUpdate(true);}
void StationUpdate(bool restore){
 if(Time::Now<stationPoll)return;
 if(restore){
    bool pending=false;
    for(int k=0;k<4;k++)if(stationState[k].Changed())pending=true;
    if(!pending)return;
 }
 stationPoll=Time::Now+60;
 try{
    auto a=cast<CGameManiaPlanet>(GetApp());
    if(!StationPlay(a) || a.Stations.Length>512){
       for(int k=0;k<4;k++)stationState[k].seen="";
       return;
    }
    int[] indices(4,-1);
    for(uint i=0;i<a.Stations.Length;i++){
       auto st=a.Stations[i];
       if(st is null || st.Title is null)continue;
       int bank=Bank(st.Title.TitleId);
       if(bank<0)continue;
       int key=bank/3;
       indices[key]=indices[key]==-1?int(i):-2;
    }
    for(int k=0;k<4;k++){
       if(indices[k]<0 || (restore && !stationState[k].Changed()))continue;
       auto st=a.Stations[indices[k]];
       if(st is null || st.Title is null || Bank(st.Title.TitleId)!=k*3)continue;
       auto app=st.ManiaApp;
       if(app is null || (app.UILayers.Length!=8 && app.UILayers.Length!=9))continue;
       auto layer=app.UILayers[4];
       if(app.UILayers.Length==9){
          auto overlay=app.UILayers[8];
          if(overlay is null || stationPanels[k].xml=="" || overlay.ManialinkPage!=stationPanels[k].xml)continue;
          if(layer is null || !layer.IsVisible || layer.AnimInProgress || layer.LocalPage is null || restore || stationFault){
             overlay.IsVisible=false;
             if(restore || stationFault)stationPanels[k].Update(app,"",0);
          }
       }
       if(layer is null || (!restore && !layer.IsVisible) || layer.AnimInProgress || layer.LocalPage is null)continue;
       string env=Environment(st.Title.TitleId);

       stationState[k].Inspect(layer.LocalPage,env,restore || stationFault);
       stationPanels[k].Update(app,env,stationState[k].readyMask);
    }
 }catch{
    if(!stationFault)warn("Station cleanup paused after a menu change");
    stationFault=true;
 }
}
#endif




