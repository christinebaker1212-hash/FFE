/* RPG Maker 4 disc 2 (Character Maker): code added behind the program's variables. */
typedef unsigned char u8; typedef unsigned short u16; typedef unsigned int u32;
#define FONT   (*(short **)0x800af0ec)          /* active font object: [0] width, [1] height, +0xc colour */
#define LINE   ((u8 *)0x801f1f60)               /* 4-bit line buffer, 0x280 bytes a row */
#define strstr_ ((char *(*)(const char *,const char *))0x8005c718)
extern const u8 font_cells[], font_adv[], font2_cells[], font2_adv[];
int rt2_cond;                                   /* the running call uses the condensed letters */
static int lead(u8 c){ return (u8)(c+0x7f)<0x1f || (u8)(c+0x20)<0x1d; }
static int adv(int c,int cond){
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
        u32 b=g[0]<<8|g[1]; u8 *p=LINE+(r+2)*0x280;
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
/* before a string is drawn: returns the text. The pose label is 128 pixels wide, longer names use condensed letters. */
const u8 *rt2_begin(int obj,int x,int y,const u8 *s){
    rt2_cond=0;
    if(*s!=1) return s;
    s=(const u8 *)pose; rt2_cond=measure(14,s,0)>129;       /* the last column is a gap */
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
const char *const rt2_blocks[16]={"0 blocks","1 block","2 blocks","3 blocks","4 blocks","5 blocks","6 blocks","7 blocks","8 blocks","9 blocks",
    "10 blocks","11 blocks","12 blocks","13 blocks","14 blocks","15 blocks"};
const char rt2_onthe[]="on the Memory Card.";
