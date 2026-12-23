/* RPG Tkool 4, disc 1: resident English text engine.
   Lives in the unused RAM between the end of bss (0x80166ee0) and overlay slot 0 (0x8016f400).
   One-byte characters 0x20-0x7e are drawn from a proportional font; two-byte characters
   keep the game's own 12x12 cells. */
typedef unsigned char u8; typedef signed char s8; typedef unsigned short u16; typedef short s16;
typedef unsigned int u32; typedef int s32;
#define R8(a)  (*(volatile u8*)(a))
#define R16(a) (*(volatile u16*)(a))
#define RS16(a) (*(volatile s16*)(a))
#define R32(a) (*(volatile u32*)(a))
extern const u8 font_cells[], font_adv[];
u8 mono;                               /* 1 = fixed 6px cells (keyboard text area) */

#define LEAD(c) ((u8)((c)+0x80)<0x20 || (c)>=0xe0)
#define CACHE ((volatile u16*)0x80159eb0)
#define SCRW R32(0x80096620)
#define SCRH R32(0x80096624)
#define COL  ((volatile u8*)0x80096788)
#define BASE ((volatile u8*)0x80096790)
#define SHA  ((volatile u8*)0x80096798)
#define PRIM (*(volatile u32*)0x800ef180)

u32 rt_next(const u8 *p,const u8 **out){
    u8 c=*p;
    if(LEAD(c)){ *out=p+2; return c|p[1]<<8; }
    *out=p+1; return c;
}

const u8 *rt_glyph_orig(const u8 *code);
const u8 *rt_glyph(const u8 *code){
    u32 c=code[0];
    if(code[1]==0 && c-0x20<0x5f) return font_cells+(c-0x20)*22;
    return rt_glyph_orig(code);
}

static u32 cadv(u32 ch){               /* advance of a character code (LE pair or ASCII) */
    if(ch>=0x100 || ch-0x20>=0x5f) return 12;
    return mono?6:font_adv[ch-0x20];
}
static u32 code_ch(u32 k){             /* compiled code -> character code; 0 = control/space cell */
    if(k>=0x2f4) return k==0xfffc?0x4081:0;
    return CACHE[k*2];
}

/* layout state shared by drawing and measuring */
typedef struct { s32 px,cells; u32 run,start; } Pos;
static void pos_reset(Pos *q){ q->px=q->cells=0; q->run=0; q->start=1; }
/* step over a space */
static void pos_space(Pos *q){ q->px+=mono?6:font_adv[0]; q->cells++; q->run++; }
/* before a visible character: runs of spaces keep column alignment */
static void pos_snap(Pos *q){
    if(q->run && (q->run>1||q->start) && !mono){ s32 t=q->cells*6; if(q->px<t) q->px=t; }
    q->run=0; q->start=0;
}

/* Default words of the "system words" screen that are longer than their 9-byte (words) or 15-byte (commands) field:
   the field holds 0x01, number, 0 and every string routine below reads the full word instead. */
static const u8 term_text[][20]={"Protection","Equipment","Special Move","Experience","No Element","Consecutive Magic","Quick-Draw Slash"};
static const u16 term_at[]={0xf3,0x132,0x144,0x195,0x19e,0x31e,0x32d};      /* offset in the settings record (checked by build1) */
#define TERMS 7
const u8 *rt_res(const u8 *s){ return s && s[0]==1 && (u8)(s[1]-1)<TERMS && !s[2] ? term_text[s[1]-1] : s; }
static u32 same(const u8 *a,const u8 *b){ while(*a==*b){ if(!*a) return 1; a++; b++; } return 0; }
u8 *rt_strcpy(u8 *d,const u8 *s){ u8 *r=d; s=rt_res(s); if(!d||!s) return 0; while((*d++=*s++)); return r; }
u32 rt_strlen(const u8 *s){ u32 n=0; s=rt_res(s); if(s) while(s[n]) n++; return n; }
u8 *rt_strcat(u8 *d,const u8 *s){ if(!d||!s) return 0; rt_strcpy(d+rt_strlen(d),s); return d; }
/* new project: store a default word */
void rt_setterm(u8 *d,const u8 *s){
    u32 i; for(i=0;i<TERMS;i++) if(same(s,term_text[i])){ d[0]=1; d[1]=i+1; d[2]=0; return; }
    rt_strcpy(d,s);
}
/* keyboard opened on a field of the working copy: show as much of the long word as fits ... */
#define WORK ((u8*)0x801ac968)
static u32 termsz(u32 i){ return i<5?9:15; }
void rt_term_open(u8 *p){
    u32 i,k; for(i=0;i<TERMS;i++) if(p==WORK+term_at[i] && p[0]==1){ for(k=0;k<termsz(i)-1;k++) p[k]=term_text[i][k]; p[k]=0; }
}
/* ... and if it was left unchanged, the long word is back afterwards */
void rt_term_norm(void){
    u32 i,k,n; u8 *p;
    for(i=0;i<TERMS;i++){ p=WORK+term_at[i]; n=termsz(i)-1; for(k=0;k<n && p[k]==term_text[i][k];k++); if(k==n && !p[n]){ p[0]=1; p[1]=i+1; p[2]=0; } }
}

/* width in 6px half cells (rounded up) of a string; widest line */
u32 rt_strw(const u8 *s){
    Pos q; u32 m=0,c; const u8 *n; pos_reset(&q); s=rt_res(s);
    if(*s=='\t') q.px=24,q.cells=4,q.start=0;
    for(;;){
        c=*s;
        if(c==0||c=='\n'){ if(q.px>(s32)m) m=q.px; if(!c) break; pos_reset(&q); s++; continue; }
        if(c=='\t'){ s+=4; continue; }
        if(c==8){ s+=2; continue; }
        if(c==' '){ pos_space(&q); s++; continue; }
        c=rt_next(s,&n); s=n; pos_snap(&q); q.px+=cadv(c); q.cells+=c>=0x100?2:1;
    }
    return (m+5)/6;
}
u32 rt_strw2(const u8 *s){ return (rt_strw(s)+1)&~1; }
/* battle message box: half cells (even) | lines<<16 */
u32 rt_boxdims(const u8 *s){
    u32 w=rt_strw2(s),n=1; s=rt_res(s); for(;*s;s++) if(*s=='\n') n++;
    if(w>48) w=48;
    return w|n<<16;
}
/* same for compiled codes, one line */
u32 rt_codew(const u16 *k){
    Pos q; u32 c; pos_reset(&q);
    for(;*k!=0xffff && *k!=0xfffe;k++){
        if(*k==0xfffd||*k==0xfffb){ k++; continue; }
        c=code_ch(*k); if(c==' '){ pos_space(&q); continue; }
        pos_snap(&q); q.px+=cadv(c); q.cells+=c>=0x100?2:1;
    }
    return (q.px+5)/6;
}

static void link(u32 *p,u32 len,u32 *ot){ p[0]=len<<24|(*ot&0xffffff); *ot=(*ot&0xff000000)|((u32)p&0xffffff); }

/* 0x8005d204: draw compiled text. returns the number of line breaks */
u32 rt_draw(s32 x,s32 y,const u16 *k,u32 *env,u32 maxcols){
    u32 *p=(u32*)PRIM,*ot=(u32*)env[1],lim,page=0,pg,lines=0,c,i,w; s32 lh=12,max=(maxcols&0xffff)*12,X,Y; Pos q;
    u32 word=1;
    y=(s16)y; x=(s16)x;
    lim=((u32)p<0x800f1d68u+98800?0x800f1d68u+98800:0x800f1d68u+197600)-0x400;
    for(i=0;i<5;i++) BASE[i]=COL[i];
    for(i=0;i<3;i++) SHA[i]=COL[i]/3;
    pos_reset(&q);
    for(;(c=*k)!=0xffff;k++){
        if(mono && q.px>=max){ pos_reset(&q); y+=lh; lines++; }
        if(c==0xfffe){ pos_reset(&q); y+=lh; lines++; word=1; continue; }
        if(c==0xfffb){ lh=*++k+12; continue; }
        if(c==0xfffd){
            c=*++k;
            COL[0]=BASE[0]*16*(c>>8&15)>>7; COL[1]=BASE[1]*16*(c>>4&15)>>7; COL[2]=BASE[2]*16*(c&15)>>7;
            for(i=0;i<3;i++) SHA[i]=COL[i]/3;
            continue;
        }
        i=code_ch(c);
        if(i==' '){ pos_space(&q); word=1; continue; }
        if(!mono){
            w=cadv(i);
            if(word && i<0x100){                  /* measure the word that starts here */
                const u16 *j; u32 e; w=0;
                for(j=k;(e=*j)<0x2f4 && (e=code_ch(e))!=' ' && e<0x100;j++) w+=cadv(e);
                if((s32)w>max) w=cadv(i);
            }
            X=q.run>1&&q.px<q.cells*6?q.cells*6:q.px;
            if(q.px && X+(s32)w-1>max){ pos_reset(&q); y+=lh; lines++; }
        }
        word=i>=0x100;
        pos_snap(&q);
        if(c<0x2f4){
            u32 st=CACHE[c*2+1]>>10;
            if((st==2||st==3) && (u32)p<lim){
                pg=c>=0x17a?0x2c0:0x300; pg=0xe1000200|pg>>6;
                if(page && pg!=page){ p[1]=page; p[2]=0; link(p,2,ot); p+=3; }
                page=pg;
                X=x+q.px-(s32)SCRW/2; Y=y-(s32)SCRH/2;
                if(mono && i<0x100) X+=(6-(s32)font_adv[i-0x20]+1)>>1;
                w=0x3b700000|(c%21)*12|((c/21)%18)*12<<8;
                p[1]=*(u32*)COL; p[2]=(X&0xffff)|Y<<16; p[3]=w; p[4]=0xc000c; link(p,4,ot); p+=5;
                X++; Y+=COL[4]==0;
                p[1]=*(u32*)SHA; p[2]=(X&0xffff)|Y<<16; p[3]=w; p[4]=0xc000c; link(p,4,ot); p+=5;
            }
        }
        q.px+=cadv(i); q.cells+=i>=0x100?2:1;
    }
    if(page){ p[1]=page; p[2]=0; link(p,2,ot); p+=3; }
    for(i=0;i<5;i++) COL[i]=BASE[i];
    PRIM=(u32)p;
    return lines&0xffff;
}
u32 rt_draw_mono(s32 x,s32 y,const u16 *k,u32 *env,u32 maxcols){ u32 r; mono=1; r=rt_draw(x,y,k,env,maxcols); mono=0; return r; }

/* ---- button captions (0x80016ef8) ----
   The game cuts them out of a picture with room for a few kanji; they are drawn as text here.
   The codes stay compiled; they are made again when the glyph cache was cleared in between. */
static const u8 cap_text[][16]={"","","Kanji","Back","Cancel","Test Play","Confirm","Delete","Preview","","","Next","Exit","Menu","Editor Settings","Copy","Paste","Cut","Parts"};
#define CAPS 19
static u16 cap_codes[CAPS][17];
static u32 cap_ok(const u16 *k,const u8 *s){
    u32 st; if(!*k) return 0;
    for(;*s;s++,k++){ if(*s==' '){ if(*k!=0xfffc) return 0; continue; } if(*k>=0x2f4 || CACHE[*k*2]!=*s) return 0; st=CACHE[*k*2+1]; if(st<0x400 || !(st&0x3ff)) return 0; }
    return *k==0xffff;
}
/* returns the x coordinate behind the caption, or 0x80000000 for the captions that stay pictures */
s32 rt_caption(u32 *ot,u32 prio,s32 x,u32 yi){
    u32 i=yi>>16,env[2],px=0; const u8 *s; u16 *k;
    if(i>=CAPS || !cap_text[i][0]) return 0x80000000;
    s=cap_text[i]; k=cap_codes[i];
    if(!cap_ok(k,s) && !((u32(*)(const u8*,u16*))0x8005cd74)(s,k)) k[0]=0;
    env[1]=ot[1]+(prio&0xffff)*4;
    x=(s16)x; if(k[0]) rt_draw(x,(s16)yi,k,env,40);
    for(;*s;s++) px+=font_adv[*s-0x20];
    return x+px+1;
}

/* ---- compiled text of open menus (0x80096fb0) ----
   The game gives each of 8 menus a fixed 468-code share. English needs more in long lists, so
   shares are now handed out back to back: a new menu starts after the highest one in use. */
#define PUSED ((volatile u8*)0x80098cf0)
u16 pool_beg[8],pool_end[8]; static u16 pool_first; u16 pool_peak,pool_fail;
#define codelen ((u32(*)(const u8*))0x8005da0c)
#define MINCAP 34   /* codes reserved for a text that can change while the menu is open (rt_cap) */
static u32 sub_size(const u32 *t){
    u32 f=t[1]>>16; const u32 *p=(const u32*)t[0];
    if(f&3){ if(f&1){ f=(f>>3&0xff)*2; return f<MINCAP?MINCAP:f; } if(!p) return 0; return codelen((const u8*)*p)+1; }
    return codelen((const u8*)p)+1;
}
static u32 list_size(u32 **l){
    u32 n=0,*i; if(!l) return 0;
    for(;(i=*l);l++) if(*i>>5&1){ n+=sub_size(i+1)+4; if(*i>>8&1) n+=sub_size(i+4); }
    return n;
}
u32 rt_pool_start(u32 slot,u32 ***w){
    u32 i,j,s,best=0xffff,need,lo=slot*468; if(slot>7) return 0;
    need=list_size(w[1])+list_size(w[0]);
    for(i=0;i<9;i++){                        /* candidates: the bottom, or behind a menu in use */
        if(i==8) s=lo; else { if(!PUSED[i]||(s=pool_end[i])<lo) continue; }
        for(j=0;j<8;j++) if(PUSED[j]&&s<pool_end[j]&&s+need>pool_beg[j]) break;
        if(j==8&&s<best) best=s;
    }
    if(best+need>3744) pool_fail++;
    pool_first=best-lo; pool_beg[slot]=best; return pool_first;
}
void rt_pool_done(u32 slot,u32 unused,u32 end){
    if(slot>7||end==pool_first) return;
    PUSED[slot]=1; end+=slot*468; pool_end[slot]=end; if(end>pool_peak) pool_peak=end;
}

/* 0x80182dd4 (overlay 1): split event text into 32-byte lines for the message window */
static const u8 garble[]="#%&*@$+=?!~^<>/|";
void rt_split(u8 *w,const u8 *s,const void *cond){
    u32 g=cond?((u32(*)(u32,const void*))0x80192668)(0x800e9cb0,cond):0,line=0,col=0,c,per,pages,i,any; u8 *d;
    g&=0xffff;
    while(line<40){
        d=w+0xb0b+line*0x21; c=*s;
        if(LEAD(c)){
            if(col>30){ d[col]=0; line++; col=0; continue; }
            if(g){ const u8 *t=(const u8*)0x8019addc+(s[1]&15)*2; d[col]=t[0]; d[col+1]=t[1]; }
            else { d[col]=c; d[col+1]=s[1]; }
            s+=2; col+=2;
        } else if(c=='\n'){ s++; d[col]=0; line++; col=0; continue; }
        else if(c==0){ d[col]=0; line++; break; }
        else { d[col]=g&&c!=' '?garble[c&15]:c; s++; col++; }
        if(col>31){ d[32]=0; line++; col=0; }
    }
    per=R16(w+0xaec); pages=line/per+(line%per!=0);
    for(i=line;i<40;i++) w[0xb0b+i*0x21]=0;
    if(pages>1){
        for(any=i=0;i<per;i++) any|=w[0xb0b+((pages-1)*per+i)*0x21];
        if(!any) pages--;
    }
    R16(w+0xaee)=pages*per; R16(w+0xae6)=0; R16(w+0xae8)=0; R16(w+0xaf0)=0;
}

#define STRLEN ((u32(*)(const u8*))0x80039ae4)
#define STRCPY ((void(*)(u8*,const u8*))0x80039a94)
#define STRCAT ((void(*)(u8*,const u8*))0x80039974)

/* 0x80017b50: number to text */
u8 *rt_itoa(u8 *d,s32 v){
    u8 t[12],*q=d; u32 u=v,n=0; if(v<0){ *q++='-'; u=-u; }
    do{ t[n++]='0'+u%10; u/=10; }while(u);
    while(n) *q++=t[--n];
    *q=0; return d;
}
/* overlay 1: price of the inn */
void rt_inn(u8 *d,const u8 *pre,const u8 *num){ STRCPY(d,pre); STRCAT(d,num); STRCAT(d,(const u8*)" "); }

/* ---- overlay 4: battle messages ---- */
#define BUF ((u8*)0x801c53d0)
#define NUM ((u8*)0x801c4bd8)
static u32 pxw(const u8 *s,u32 n){ u8 t[104]; u32 i; if(n>103) n=103; for(i=0;i<n;i++) t[i]=s[i]; t[n]=0; return rt_strw(t); }
/* 0x801b0238: queue a battle message; lines wider than the box are broken at a space */
void rt_battle_queue(const u8 *s){
    u32 n=STRLEN(s),slots,i,mode=R32(0x800ec3f8)>>28&7,cut,k; u8 *q,*d,*e;
    if(mode==3||n==0) return;
    slots=R8(0x801c4861)>2?0x705:0x10;
    for(i=0;i<slots;i++){
        q=(u8*)(i<16?0x801c4cd0:0x801c59c0)+i*100;
        if(*q) continue;
        d=q+1; e=q+99;                                   /* text up to 98 bytes */
        while(*s && d<e){
            for(k=cut=0;s[k]&&s[k]!='\n';){
                if(s[k]==' ' && pxw(s,k)<=48) cut=k;
                k+=LEAD(s[k])?2:1;
            }
            if(pxw(s,k)>48 || (u32)(e-d)<k){
                if((u32)(e-d)<k) while(cut && (u32)(e-d)<cut) for(cut--;cut&&s[cut]!=' ';) cut--;
                if(!cut){ if(d>q+1) break; cut=k<=48?k:48; }
                k=cut;
            }
            for(cut=0;cut<k;cut++) *d++=s[cut];
            s+=k; if(*s==' '||*s=='\n') s++;
            if(*s) *d++='\n';
        }
        if(d>q+1 && d[-1]=='\n') d--;
        *d=0;
        if(mode==1) *q=0x2d; else if(mode==0) *q=0x5a; else if(mode==2) *q=0x16; else if(mode==4) *q=1;
        if(!*s) return;
    }
}
/* one more name in a list of learned / obtained things, two to a line */
void rt_list_add(u8 *slot,const u8 *name){
    u32 i=(slot-BUF)/24,n=STRLEN(BUF),l=0,k;
    if(n+27+STRLEN(name)>98){ rt_battle_queue(BUF); BUF[0]=0; n=0; i=0; }
    if(n){
        if(!(i&1)) BUF[n++]='\n';
        else {
            for(k=n;k&&BUF[k-1]!='\n';k--) l++;
            do BUF[n++]=' '; while(++l<24);
        }
        BUF[n]=0;
    }
    STRCAT(BUF,name);
}
void rt_cat_el(u8 *b,const u8 *s){ u32 n=STRLEN(b); if(n && b[n-1]!=' ') STRCAT(b,(const u8*)", "); STRCAT(b,s); }
void rt_cat_sp(u8 *b,const u8 *s){ STRCAT(b,(const u8*)" "); STRCAT(b,s); }
void rt_cat_nt(u8 *b,const u8 *s){ STRCAT(b,NUM); rt_cat_sp(b,s); }

/* ---- keyboard (overlay 3): text may hold one-byte characters ---- */
#define KBUF  ((u8*)R32(0x80181d44))
#define KFLG  R32(0x80181d48)
#define KPOS  RS16(0x80182570)
#define KSEL  RS16(0x80182572)
#define KCACHE R16(0x80182574)
#define KLASTC R16(0x80182578)
#define KOVR  R8(0x80182569)
#define KTOP  R8(0x8018256f)
#define KMAX  ((s32)(KFLG&0x7ff))
#define KROWB ((s32)(KFLG>>11&0x3f))
#define KROWS ((s32)((KFLG>>17&7)*(KFLG>>20&15)))
#define kb_refresh ((void(*)(void))0x8017b05c)
#define kb_shift ((void(*)(s32,s32))0x8017ac80)
#define kb_xy ((void(*)(s32,s16*,s16*))0x8017aa14)

static s32 clen(const u8 *p){ return *p && LEAD(*p) && p[1] ? 2 : 1; }
s32 kb_selend(s32 p){ const u8 *b=KBUF; return p+(b[p]?clen(b+p):0); }
static void sel_range(s32 *a,s32 *e){ s32 p=KPOS,q=KSEL; *a=p<q?p:q; *e=kb_selend(p<q?q:p); }
/* 0x8017b744: size of the selection as stored in the dictionary (a line break takes two bytes) */
s32 kb_sellen(void){ const u8 *b=KBUF; s32 a,e,n=0; for(sel_range(&a,&e);a<e&&b[a];a++) n+=b[a]=='\n'?2:1; return n; }
/* 0x8017bca0: copy the selection */
void kb_copy(u8 *d){
    const u8 *b=KBUF; s32 a,e,n=0;
    for(sel_range(&a,&e);a<e&&b[a];){
        if(b[a]=='\n'){ if(n+2>32) break; d[n++]=0xf0; d[n++]=0x86; a++; }
        else { s32 l=clen(b+a); if(n+l>32) break; while(l--) d[n++]=b[a++]; }
    }
    d[n]=0;
}
static s32 kb_norm(s32 p){             /* move back to a character boundary */
    const u8 *b=KBUF; s32 i=0,n; if(p<0) return 0;
    while(i<p){ if(!b[i]) return i; n=clen(b+i); if(i+n>p) return i; i+=n; }
    return p;
}
void kb_fixtail(void){
    u8 *b=KBUF; s32 i=0,m=KMAX;
    while(i<m-1 && b[i]){ if(LEAD(b[i])){ if(i+1>=m-1 || !b[i+1]){ b[i]=0; if(i+1<m) b[i+1]=0; return; } i+=2; } else i++; }
    if(i<m) b[i]=0;
}
void kb_trim(void){ ((void(*)(void))0x8017af08)(); kb_fixtail(); KCACHE=0xffff; }

static const u8 sym[]={0x40,' ',0x43,',',0x44,'.',0x46,':',0x47,';',0x48,'?',0x49,'!',0x4f,'^',0x51,'_',0x5e,'/',0x5f,'\\',0x60,'~',0x62,'|',
 0x65,'`',0x66,'\'',0x67,'"',0x68,'"',0x69,'(',0x6a,')',0x6d,'[',0x6e,']',0x6f,'{',0x70,'}',0x7b,'+',0x7c,'-',0x81,'=',0x83,'<',0x84,'>',
 0x90,'$',0x93,'%',0x94,'#',0x95,'&',0x96,'*',0x97,'@',0,0};
u32 rt_sj2asc(u32 hi,u32 lo){
    const u8 *t;
    if(hi==0x82){ if(lo-0x4f<10) return lo-0x4f+'0'; if(lo-0x60<26) return lo-0x60+'A'; if(lo-0x81<26) return lo-0x81+'a'; return 0; }
    if(hi==0x81) for(t=sym;*t;t+=2) if(*t==lo) return t[1];
    return 0;
}
u32 rt_asc2sj(u32 c){                  /* returns hi<<8|lo */
    const u8 *t;
    if(c-'0'<10) return 0x824f+c-'0'; if(c-'A'<26) return 0x8260+c-'A'; if(c-'a'<26) return 0x8281+c-'a';
    for(t=sym;*t;t+=2) if(t[1]==c) return 0x8100|*t;
    return 0x8140;
}
/* overlay 1: compare a password event's answer with the four characters entered */
u32 rt_pwcmp(const u8 *a,const u8 *b){
    u32 i,x,y;
    for(i=0;i<4;i++){
        if(!*a) x=0x8140; else if(LEAD(*a)){ x=*a<<8|a[1]; a+=2; } else x=rt_asc2sj(*a++);
        if(!*b) y=0x8140; else if(LEAD(*b)){ y=*b<<8|b[1]; b+=2; } else y=rt_asc2sj(*b++);
        if(x!=y) return 1;
    }
    return 0;
}
/* insert (or overwrite with) one character of n bytes; 0 = no room */
static s32 kb_raw(u32 c0,u32 c1,s32 n){
    u8 *b=KBUF; s32 p=KPOS,o; s16 x,y; KCACHE=0xffff; kb_xy(p,&x,&y);
    if(c0=='\n' && y>=KROWS-1) return 0;
    if(KOVR==0||!b[p]||(b[p]=='\n'&&c0!='\n')) kb_shift(p,n);
    else { o=clen(b+p); if(n!=o) kb_shift(p,n-o); }
    if(p+n>KMAX-1) return 0;
    b[p]=c0; if(n==2) b[p+1]=c1;
    if(c0!='\n' && y>=KROWS-1 && (s32)KLASTC<=x+n) return 0;   /* stay on the last character */
    KPOS=p+n; return 1;
}
static void kb_done(void){ KCACHE=0xffff; kb_trim(); KPOS=kb_norm(KPOS); KCACHE=0xffff; kb_refresh(); }
void kb_putc(u32 hi,u32 lo){ u32 a=rt_sj2asc(hi,lo); if(a) kb_raw(a,0,1); else kb_raw(hi,lo,2); kb_done(); }
/* 0x8017c7d0: insert a dictionary entry or the clipboard */
void kb_paste(const u8 *s){
    while(*s){
        s32 n=clen(s); u32 a=s[0],b=s[1]; if(n==2 && a==0xf0 && b==0x86) a='\n',n=1,s++;
        s+=n; if(!kb_raw(a,b,n)) break;
    }
    kb_done();
}
/* key under the cursor of the main key grid; w = window */
void kb_key(u8 *w){
    s32 c=((s32)R32(w+0x14)<<16)>>26,r=((s32)R32(w+0x14)<<10)>>26; const u8 *t;
    if(c==5){ kb_putc(0x81,0x40); return; }
    if(c>5) r+=10;
    t=(const u8*)((u32*)R32(0x80180874+R8(0x80182567)*4))[r]+(c%6)*2;
    kb_putc(t[0],t[1]);
}
static s32 kb_prev(s32 p){ return p>0?kb_norm(p-1):0; }
void kb_del(void){
    u8 *b=KBUF; s32 p=KPOS,q,n,i,l=STRLEN(b);
    if(!l) return;
    if(p==0){ q=0; n=clen(b); } else { q=kb_prev(p); n=p-q; }
    for(i=q;i+n<=l;i++) b[i]=b[i+n];
    for(;i<l;i++) b[i]=0;
    KPOS=q; KCACHE=0xffff; kb_refresh();
}
void kb_left(void){
    s32 o=KPOS; KPOS=kb_prev(o);
    if(KSEL<0||o==KPOS||kb_sellen()<0x21) kb_refresh(); else KPOS=o;
}
void kb_right(void){
    u8 *b=KBUF; s32 o=KPOS,n; s16 x,y; KCACHE=0xffff; kb_xy(o,&x,&y); n=clen(b+o);
    if(y+1<KROWS || x+n<(s32)KLASTC){
        if(o+n<=(s32)STRLEN(b)) KPOS=o+n;
        if(KSEL<0||o==KPOS||(b[KPOS]&&kb_sellen()<0x21)) kb_refresh(); else KPOS=o;
    }
}
s32 kb_at(s32 x,s32 y){                /* 0x8017ab50: position at a column and row */
    const u8 *b=KBUF; s32 cx=0,cy=0,i; x=(s16)x; y=(s16)y;
    for(i=0;b[i];i++){
        if(b[i]=='\n'||KROWB<=cx+1){ if(cy==y && b[i]!='\n' && cx==x) return kb_norm(i); cy++; cx=0; if(y<cy) return kb_norm(i); }
        else { if(cx==x&&cy==y) return kb_norm(i); cx++; }
    }
    if(cy!=y) return KPOS;
    if(KROWS-1<=cy && (s32)KLASTC<=cx) i--;
    return kb_norm(i);
}
/* tail of the cursor drawing: a one-byte character gets a 6px cursor. a0 = primitive after the cursor */
u32 kb_curfix(u32 next){ const u8 *b=KBUF+KPOS; if(*b && *b!='\n' && clen(b)==1) R16(next-0x18+0xc)=6; return ((u32(*)(u32))0x8003d054)(next); }

/* ---- overlay 1: speaker name plates (96px) ---- */
u16 name_codes[40];
static u32 namex(const u16 *k){ s32 w=rt_codew(k); return w>16?8:8+(16-w)*3; }
u32 rt_name1(void){ return namex((const u16*)0x8019d03c+R8(0x8019dafe)*0x2a8); }
u32 rt_name2(void){ return namex(name_codes); }

/* ---- overlay 4: battle message box (0x801b0000) ---- */
#define compile ((u32(*)(const u8*,void*))0x8005cd74)
void rt_battle_box(u8 *s){
    u32 n=STRLEN(s),d; u8 *w;
    if(R32(0x801c4c00)) return;
    if(n>1 && s[n-2]==7 && s[n-1]==7){
        s[n-2]='!'; s[n-1]=0; ((void(*)(u32,u32,u32))0x8005e3a8)(R32(0x800ec3fc)>>19&0x7f,0xb,0);
    }
    d=rt_boxdims(s); compile(s,(void*)0x801c4c04);
    w=(u8*)((u32(*)(void))0x80016528)(); R32(0x801c4c00)=(u32)w;
    *(s16*)(w+4)=(d&0xffff)*6+2; *(s16*)(w+6)=(d>>16)*12+2;
    *(s16*)w=((s32)SCRW-*(s16*)(w+4))/2; *(s16*)(w+2)=0x10;
    w[0x13]=0; w[0x11]=1; w[0x18]=0x20; w[0x14]=0x20; w[0x19]=0x20; w[0x15]=0x20; w[0x1a]=0x80; w[0x16]=0x80;
    *(u32*)(w+0x24)=0x801b30b8; *(u32*)(w+0x28)=0; *(u32*)(w+0x2c)=0x801b30c0; *(u32*)(w+0x30)=0x801b3108;
    *(u32*)(w+0x34)=0; *(u32*)(w+0x38)=0;
    ((void(*)(void*,u32))0x8001660c)(w,0);
}

/* ---- game title in big sprite letters (0x80034f7c) ----
   Three 24x24 fonts; title_met holds left edge and advance of each of the 100 cells per font. */
extern const u8 title_met[];
#define TITLE ((const u8*)R32(0x800e9814))
static s32 title_cell(u32 hi,u32 lo){
    u32 i,n=0; const u8 *t;
    for(i=0;i<20;i++) for(t=(const u8*)((u32*)0x8006adec)[i];*t;t+=2,n++) if(t[0]==hi&&t[1]==lo) return n;
    return -1;
}
static const u8 *title_step(const u8 *s,s32 *cell,s32 *adv){
    u32 c=*s,h,l; const u8 *m;
    if(LEAD(c)){ h=c; l=s[1]; s+=2; } else { if(c==' '){ *cell=-1; *adv=8; return s+1; } l=rt_asc2sj(c); h=l>>8; l&=0xff; s++; }
    *cell=title_cell(h,l); m=title_met+(R32((u32)TITLE+0x50)>>12&3)%3*200+*cell*2;
    *adv=*cell<0?17:m[1]; return s;
}
static s32 title_width(const u8 *s,const u8 *e){ s32 c,a,w=0; while(s<e){ s=title_step(s,&c,&a); w+=a; } return w; }
void rt_title(u32 env){
    const u8 *s=TITLE,*e=s+STRLEN(s),*b=0,*p; u32 pos=R32((u32)s+0x50)>>18&3,n=0,line; s32 W=SCRW,H=SCRH,y,c,a,best=0x7fff; s16 xy[2],uv[2];
    s32 x;
    y=(pos==1?H/2:pos==2?H-0x28:0x28)-0x1b;
    if(title_width(s,e)>W-8){                       /* two lines, broken at the space nearest the middle */
        for(p=s;p<e;p+=LEAD(*p)?2:1) if(*p==' '){ x=title_width(s,p)-title_width(p+1,e); if(x<0) x=-x; if(x<best) best=x,b=p; }
    }
    if(b) y-=pos==1?12:pos==2?24:0;
    for(line=0;line<(b?2u:1u);line++){
        const u8 *q=line?b+1:s,*z=line||!b?e:b;
        x=(W-title_width(q,z))/2;
        while(q<z){
            q=title_step(q,&c,&a);
            if(c>=0){
                const u8 *m=title_met+(R32((u32)s+0x50)>>12&3)%3*200+c*2;
                xy[0]=x-m[0]; xy[1]=y; uv[0]=c%10*24; uv[1]=c/10*24;
                ((void(*)(u32,s32,s16*,s16*))0x80034990)(env,n,xy,uv);
            }
            n++; x+=a;
        }
        y+=24;
    }
}

/* ---- name inside a memory card title (0x800555d8) ----
   RPG Maker 4: 16 characters from 0x20. Character Maker, English disc 2: "Character Maker " to 0x20, 12-byte name, kind of data.
   Character Maker, Japanese: キャラツク　kind　name. Music Maker 3 (Japanese software): 32-byte heading, then the name.
   Monster names start with a 4-byte size tag that is not shown. */
static u32 begins(const u8 *a,const char *b){ while(*b) if(*a++!=(u8)*b++) return 0; return 1; }
const u8 *rt_svname(const u8 *t){
    static const char tag[]="\x82\x72\x81\x7c\x82\x6b\x82\x6b\x82\x6b\x81\x7c\x82\x6c\x81\x7c";     /* Ｓ－ ＬＬ Ｌ－ Ｍ－ */
    const u8 *n; u8 *o=(u8*)0x80155830; u32 i,k,mon=0;
    if(begins(t,"RPG Maker 4 ")||begins(t,"\x82\x71\x82\x6f\x82\x66\x83\x63")){ for(i=0;i<16;i++) o[i]=t[32+i]; return o; }
    if(begins(t,"Character Maker  ")){ n=t+32; mon=begins(t+45,"Monster"); }
    else if(begins(t,"\x83\x4c\x83\x83\x83\x89\x83\x63\x83\x4e\x81\x40")){
        mon=begins(t+12,"\x83\x82\x83\x93"); n=t+12; while(*n&&!begins(n,"\x81\x40")) n+=2; if(*n) n+=2;
    }
    else if(begins(t,"\x89\xb9\x8a\x79\x83\x63")) return t+32;
    else return t;
    if(mon) for(i=0;i<16;i+=4){ for(k=0;k<4&&n[k]==(u8)tag[i+k];k++); if(k==4){ n+=4; mon=4; break; } }
    for(i=0;i<(mon==4?8u:12u)&&n[i];i++) o[i]=n[i];
    o[i]=0; return o;
}
