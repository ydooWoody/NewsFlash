#if TURBO
// Project the 120 x 60 design plane through the measured Home sign corners.
// Negative y continues the same plane above the untouched native thumbnail.
float signX, signY, signScale;
vec2 ProjectSign(float x,float y){
    float u=x/120, v=y/60;
    float k=signScale/(1+0.16762386f*u-0.08462497f*v);
    return vec2(signX+k*(131.89267921f*u-0.91475228f*v-59.5f),
                signY+k*(19.84960559f*u+58.12631470f*v));
}
void Panel(UI::DrawList@ d,float x,float y,float w,float h,float slant,vec4 tint){
    d.AddQuadFilled(ProjectSign(x+slant,y),ProjectSign(x+w+slant,y),
                    ProjectSign(x+w,y+h),ProjectSign(x,y+h),tint);
}
// Condensed racing alphabet. Coordinate pairs trace each stroke, / lifts the pen.
const string alphabet="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ#.: -_";
const string[] paths={
    "011030414536160501","02102026/0646","011030414223050646","0040223243453606/1232",
    "4046/30030444","4000033344453606","40100105163645443303","004016",
    "011030414233120201/1204051636454433","430301103041453606",
    "060110304146/0343","06003041423303/3344453606","401001051646","06002041452606",
    "40000646/0333","400006/0333","4010010516464323","0006/4046/0343","0040/2026/0646",
    "004045361605","0006/400346","000646","0600234046","06004640","011030414536160501",
    "06003041423303","011030414536160501/2446","06003041423303/2346","40100102133344453606",
    "0040/2026","000516364540","002640","0006234640","0046/4006","002340/2326","00400646",
    "1016/3036/0242/0444","2526","2122/2425","","0343","0646"
};
bool FitsSign(string s){
    if(s.Length==0 || s.Length>11)return false;
    for(int i=0;i<s.Length;i++)if(alphabet.IndexOf(s.SubStr(i,1))<0)return false;
    return true;
}
void Lettering(UI::DrawList@ d,string s,float center,float y,float height,float limit,vec4 ink){
    float sy=height/6;
    float span=6.2f*s.Length-2.2f;
    float sx=Math::Min(sy,limit/span);
    float origin=center-(span*sx+height*0.14f)*0.5f;
    float weight=Math::Min(sx*0.64f,sy*0.59f);
    for(int i=0;i<s.Length;i++){
        int idx=alphabet.IndexOf(s.SubStr(i,1));
        if(idx<0)return;
        string path=paths[idx];
        float px=0, py=0;
        bool pen=false;
        for(int j=0;j<path.Length;){
            if(path[j]==47){pen=false;j++;continue;}
            float v=float(path[j+1]-48)*sy;
            float x=origin+6.2f*i*sx+float(path[j]-48)*sx+(height-v)*0.14f;
            float yy=y+v;
            j+=2;
            if(pen){
                float dx=x-px,dy=yy-py;
                float scale=weight/Math::Sqrt(dx*dx+dy*dy);
                float a=dx*scale,b=dy*scale;
                float ex=a*0.55f,ey=b*0.55f;
                d.AddQuadFilled(ProjectSign(px-ex+b,py-ey-a),ProjectSign(x+ex+b,yy+ey-a),
                                ProjectSign(x+ex-b,yy+ey+a),ProjectSign(px-ex-b,py-ey+a),ink);
            }
            px=x;py=yy;pen=true;
        }
    }
}
void DrawHeader(UI::DrawList@ d,float mid,float top,float unit,string result,string player,string day,string delta){
    auto parts=result.Split("   /   ");
    if(unit<3.5f || parts.Length!=2 || !FitsSign(parts[0]) || !FitsSign(parts[1]))return;
    signX=mid; signY=top; signScale=unit;
    vec4 black=vec4(0.045f,0.052f,0.072f,1), yellow=vec4(1,0.85f,0.02f,1);
    vec4 white=vec4(1,1,0.97f,1);
    Panel(d,0,-17,120,17,0,black);
    Panel(d,0,-16.5f,119.5f,0.45f,0,yellow);
    Panel(d,0.5f,-16,25,15.5f,0,yellow);
    Panel(d,22,-16,5,15.5f,4,yellow);
    Panel(d,29,-16,1.4f,15.5f,4,yellow);
    Panel(d,85,-16,0.45f,15.5f,4,white);
    Lettering(d,"WR",15,-14.4f,3.5f,25,black);
    Lettering(d,parts[0],14,-9,6.8f,22,black);
    if(FitsSign(delta)){
        Lettering(d,parts[1],59,-14.5f,7.4f,49,white);
        Lettering(d,delta,59,-5.9f,3.8f,34,yellow);
    }else Lettering(d,parts[1],59,-13.6f,10.8f,49,white);
    string who=player.ToUpper();
    string date=day.ToUpper();
    if(FitsSign(date))Lettering(d,date,104,-13.6f,3.3f,25,yellow);
    if(FitsSign(who))Lettering(d,who,102.8f,-7.6f,4.3f,28,white);
}
#endif