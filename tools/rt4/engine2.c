/* RPG Maker 4 disc 2 (Character Maker): code added behind the program's variables. */
typedef unsigned char u8; typedef unsigned short u16; typedef unsigned int u32;
#define FONT   (*(short **)0x800af0ec)          /* active font object: [0] width, [1] height, +0xc colour */
#define LINE   ((u8 *)0x801f1f60)               /* 4-bit line buffer, 0x280 bytes a row */
#define strstr_ ((char *(*)(const char *,const char *))0x8005c718)
extern const u8 font_cells[], font_adv[], font2_cells[], font2_adv[];
int rt2_cond;                                   /* the running call uses the condensed letters; 2: narrower gaps too */
static int lead(u8 c){ return (u8)(c+0x7f)<0x1f || (u8)(c+0x20)<0x1d; }
static int adv(int c,int cond){
    if(cond==2 && c==' ') return 2;
    if(cond==2 && c=='/') return 3;
    if(cond && font2_adv[c-0x20]) return font2_adv[c-0x20];
    return font_adv[c-0x20];
}
/* in place of the 8-pixel half-width glyph: draws one letter, returns the next x */
int rt2_half(int c,int x){
    int w,r,i,cond=rt2_cond; const u8 *g; u8 col;
    if(c<0x20 || c>0x7e) return x+8;
    w=adv(c,cond); col=(u8)FONT[6]&15;
    g=(cond && font2_adv[c-0x20])? font2_cells : font_cells;
    g+=(c-0x20)*22;
    for(r=0;r<11;r++,g+=2){
        u32 b=g[0]<<8|g[1]; if(b && cond==2 && c=='/') b=r<5? 0x4000 : 0x8000; u8 *p=LINE+(r+2)*0x280;
        for(i=x;b&0xffff;b<<=1,i++) if(b&0x8000){ u8 *q=p+(i>>1); *q=i&1? (*q&15)|col<<4 : (*q&0xf0)|col; }
    }
    return x+w;
}
static int measure(int full,const u8 *s,int cond){
    int n=0;
    for(;*s && *s!='\n';){
        if(lead(*s)){ n+=full; s+=2; continue; }
        if(*s>=0x20 && *s<0x7f) n+=adv(*s,cond);
        s++;
    }
    return n;
}
/* in place of the program's own measuring function */
int rt2_measure(short w,int gap,const u8 *s){ return s? measure(w+gap,s,0)-gap : 0; }
static char *put(char *d,const char *s){ while((*d=*s)) d++,s++; return d; }
/* The pose label "<pose>/<number>" was put together in a 16 to 24-byte stack buffer; English names are longer, so the text
   is kept here and the stack buffer only gets the mark 01. */
static char pose[48];
void rt2_pose(char *d,const char *s){ d[0]=1; d[1]=0; put(pose,s); }
void rt2_poseadd(char *d,const char *s){ char *p=pose; while(*p) p++; put(p,s); }
/* before a string is drawn: returns the text. The pose label is 128 pixels wide, a line of the list on the test screen (its
   texture lies below y 0x100) 110; longer names use condensed letters. */
const u8 *rt2_begin(int obj,int x,int y,const u8 *s){
    int max=y>=0x100? 110 : 128;
    rt2_cond=0;
    if(*s!=1) return s;
    s=(const u8 *)pose;
    while(rt2_cond<2 && measure(14,s,rt2_cond)-1>max) rt2_cond++;       /* the last column is a gap */
    return s;
}
void rt2_copyto(char *d,const char *pose){ put(put(d,"Copy to "),pose); }

/* ASCII to full-width conversion is replaced by a copy: the letters stay half-width. Save titles are laid out as
   two 32-character lines padded with spaces; the padding becomes one line break. */
char *rt2_copy(const u8 *s,char *dst){
    char *d=dst; int i=0,sp=0;
    while(i<64 && s[i]){
        u8 c=s[i];
        if(i==32 && sp>1){ d-=sp; if(d!=dst) *d++='\n'; }
        if(lead(c)){ *d++=c; *d++=s[i+1]; i+=2; sp=0; continue; }
        i++;
        if(c==' '){
            if(d-dst>=2 && (u8)d[-2]==0x81 && (u8)d[-1]==0x40 && !sp){ while(d-dst>=2 && (u8)d[-2]==0x81 && (u8)d[-1]==0x40) d-=2; }
            *d++=' '; sp++; continue;
        }
        sp=0;
        if(c=='@'){ *d++=0x81; *d++=0x97; }
        else if(c=='_'){ *d++=0x81; *d++=0x51; }
        else if(c=='~'){ *d++=0x81; *d++=0x60; }
        else if(c>' ') *d++=c;
    }
    d-=sp; *d=0; return dst;
}
static const char head[]="Character Maker                 ";
static int english(const char *t){ int i; for(i=0;i<16;i++) if(t[i]!=head[i]) return 0; return 1; }
/* title of a save: 32 characters of program name, the 12-byte name, the kind of data */
void rt2_title(char *d,const char *type,const char *name){
    int i;
    d=put(d,head);
    for(i=0;i<12 && name[i];i++) *d++=name[i];
    for(;i<12;i+=2){ *d++=0x81; *d++=0x40; }
    *d++=' '; put(d,type);
}
/* the name inside a save title, English or Japanese */
static char namebuf[16];
char *rt2_name(const char *t){
    int i;
    if(!english(t)) return strstr_(strstr_(t,"\x81\x40")+2,"\x81\x40")+2;
    for(i=0;i<12;i++) namebuf[i]=t[32+i];
    namebuf[12]=0; return namebuf;
}
/* what the overwrite question shows of a title */
void rt2_which(char *d,const char *t){ if(english(t)) rt2_copy((const u8 *)t+32,d); else put(d,t+12); }
/* The pattern name of the monster window comes from a texture with outlined letters, 16-pixel cells: digits in row 0, capitals from
   column 1 of row 1, small letters from column 2 of row 3. High digit: empty columns on the left, low digit: step to the next. */
static const u8 sheet_num[]={0x07,0x33,0x07,0x07,0x08,0x07,0x07,0x07,0x07,0x07};
static const u8 sheet_cap[]={0x09,0x08,0x08,0x08,0x08,0x08,0x08,0x08,0x32,0x16,0x07,0x08,0x0a,0x08,0x08,0x08,0x09,0x08,0x08,0x0a,0x08,0x08,0x0a,0x08,0x0a,0x08};
static const u8 sheet_low[]={0x17,0x17,0x17,0x17,0x17,0x25,0x09,0x17,0x32,0x14,0x17,0x23,0x08,0x17,0x18,0x17,0x17,0x25,0x17,0x26,0x18,0x17,0x0a,0x17,0x18,0x17};
#define sheet_full ((void (*)(int,int,int,int,int,int,int,const u8 *))0x8003f0b4)
#define sprite ((void (*)(void *,void *,int))0x8006a6f0)
void rt2_sheet(int x,int y,int tp,int cx,int cy,int z,int rgb,const u8 *s){
    struct{ u32 attr; short x,y; u16 w,h,tp; u8 u,v; u16 cx,cy; u8 r,g,b,pad; short mx,my,sx,sy; u32 rot; } q;
    if(lead(*s)){ sheet_full(x,y,tp,cx,cy,z,rgb,s); return; }
    q.attr=0x40; q.y=y; q.w=11; q.h=12; q.tp=tp; q.cx=cx; q.cy=cy; q.r=q.g=q.b=rgb; q.mx=q.my=0; q.sx=q.sy=0x1000; q.rot=0;
    x-=2;                                       /* "Breathing 2" just fills the 72-pixel box */
    for(;*s;s++){
        int c=*s,n; u8 m;
        if(c>='0' && c<='9') n=c-'0',m=sheet_num[n];
        else if(c>='A' && c<='Z') n=c-'A'+0x11,m=sheet_cap[c-'A'];
        else if(c>='a' && c<='z') n=c-'a'+0x32,m=sheet_low[c-'a'];
        else { x+=3; continue; }
        q.u=(n&15)<<4; q.v=n&0xf0; q.x=x-(m>>4);
        sprite(&q,(void *)(0x801f1e08+*(int *)0x800af054*0x14),z);
        x+=m&15;
    }
}
const char *const rt2_blocks[16]={"0 blocks","1 block","2 blocks","3 blocks","4 blocks","5 blocks","6 blocks","7 blocks","8 blocks","9 blocks",
    "10 blocks","11 blocks","12 blocks","13 blocks","14 blocks","15 blocks"};
const char rt2_onthe[]="on the Memory Card.";
