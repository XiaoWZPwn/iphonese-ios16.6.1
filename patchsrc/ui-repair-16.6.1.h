/* Local 20G81 repairs derived from captured device failures. No global GPU
 * capability overrides: change Pride's two fixed 4096x1x1 compute dispatches.
 * Camera limits only CAMApplication's window orientation mask, leaving its
 * motion-based capture orientation and control transforms unchanged.
 */
static void ui_repair_uuid(const unsigned char expected[16]) {
 if(memcmp(b+88,expected,16))die("UI repair requires reviewed 20G81 subcache UUID");
}
static void ui_repair_words(uint64_t address,const uint32_t *expected,size_t count) {
 size_t at=offset(address,count*4);
 for(size_t i=0;i<count;i++)if(u32(at+i*4)!=expected[i])die("UI repair original instructions differ");
}
static void camera_window_portrait(Image im) {
 static const unsigned char uuid[]={0x92,0xdd,0x2f,0x0f,0x51,0xa4,0x38,0xd4,0xbf,0x91,0xb9,0x09,0xcb,0xff,0x39,0x5b};
 static const uint32_t original[]={0x528003c0,0xd65f03c0,0xa9be4ff4,0xa9017bfd};
 ui_repair_uuid(uuid);
 const uint64_t method=UINT64_C(0x1cd39b008);
 if(method<im.va||method+sizeof(original)>im.text_end)die("Camera window method outside image");
 ui_repair_words(method,original,N(original));
 edit(offset(method,4),0x52800040); /* UIInterfaceOrientationMaskPortrait = 2 */
 printf("CameraUI: CAMApplication window mask -> portrait; capture/control orientation remains native\n");
}
static void pride_a9_dispatch(Image im,const char *input) {
 static const unsigned char uuid[]={0x3f,0x4f,0xb2,0x41,0xfe,0x61,0x36,0xf7,0x87,0x16,0x47,0x95,0x42,0x2d,0x9d,0xdd};
 static const uint32_t original[]={
  0x52820000,0x94000591,0x3dc02fe0,0x3d801be0,0xf94063f6,0x9102c3e8,
  0x52800400,0x9400058b,0x3dc02fe0,0xf94063e8,0xf0bfff29,0x9129b521,
  0x3dc01be1,0x3d802fe1,0xf90063f6,0x3c8883e0,0xf9004fe8,0x9102c3e2,
  0x910223e3,0xaa1303e0,0x9517598a,0xf0bfff28,0x913e1d01,0xaa1303e0,0x95175986
 };
 /* r1 reached the second simulation dispatch, then aborted at return offset
  * 0xc3cc. Both calls use MTLSizeMake(4096) and MTLSizeMake(32).
  * Validate the complete second argument setup, not just the selector load. */
 static const uint32_t simulation[]={
  0x52820000,0x940004db,0x3dc00fe0,0x3d8003e0,0xf94023f6,0x9100c3e8,
  0x52800400,0x940004d5,0x3dc00fe0,0xf94023e8,0xf0bfff29,0x9129b521,
  0x3dc003e1,0x3d800fe1,0xf90023f6,0x3c8183e0,0xf90017e8,0x9100c3e2,
  0x910063e3,0xaa1303e0,0x951758d4,0x90bfd008,0x911fdd01,0xaa1303e0,0x951758d0
 };
 static const uint32_t make_size[]={0xf9000100,0x52800029,0x4e080d20,0x3c808100,0xd65f03c0};
 ui_repair_uuid(uuid);
 if(im.va!=UINT64_C(0x203284000))die("unsupported PridePoster image address");
  ui_repair_words(UINT64_C(0x2032900a0),original,N(original));
  ui_repair_words(UINT64_C(0x203290378),simulation,N(simulation));
 ui_repair_words(UINT64_C(0x2032916e8),make_size,N(make_size));
 /* Check the selector anchor in the matching .01 sibling before using it.
  * It remains a read-only C string; no new pointer/fixup is introduced. */
 size_t n=strlen(input);
 if(n<3||strcmp(input+n-3,".37"))die("Pride repair expects .37 subcache");
 char *path=malloc(n+1);if(!path)die("out of memory");
 memcpy(path,input,n+1);memcpy(path+n-3,".01",3);
 FILE *f=fopen(path,"rb");free(path);if(!f)die("missing Pride selector sibling");
 unsigned char header[104];if(fread(header,1,sizeof header,f)!=sizeof header)die("short selector cache");
 static const unsigned char selector_uuid[]={0x32,0xdb,0xf5,0x43,0xf3,0x50,0x34,0x79,0x81,0x48,0x07,0xfe,0x24,0xef,0x4c,0x45};
 if(memcmp(header,"dyld_v1   arm64\0",16)||memcmp(header+88,selector_uuid,16))die("Pride selector sibling UUID differs");
 uint32_t mo=(uint32_t)header[16]|(uint32_t)header[17]<<8|(uint32_t)header[18]<<16|(uint32_t)header[19]<<24;
 uint32_t count=(uint32_t)header[20]|(uint32_t)header[21]<<8|(uint32_t)header[22]<<16|(uint32_t)header[23]<<24;
 if(!count||count>64||fseek(f,mo,SEEK_SET))die("invalid selector cache mappings");
 uint64_t selector=UINT64_C(0x1824ee838),fileoff=0;unsigned found=0;
 for(uint32_t i=0;i<count;i++){
  uint64_t row[4];if(fread(row,1,32,f)!=32)die("short selector mapping");
  if(selector>=row[0]&&selector-row[0]<row[1]){fileoff=row[2]+selector-row[0];found++;}
 }
 char text[sizeof("dispatchThreadgroups:threadsPerThreadgroup:")];
 if(found!=1||fseek(f,(long)fileoff,SEEK_SET)||fread(text,1,sizeof text,f)!=sizeof text||fclose(f)||
    memcmp(text,"dispatchThreadgroups:threadsPerThreadgroup:",sizeof text))die("Pride dispatch selector differs");
 static const uint64_t widths[]={UINT64_C(0x2032900a0),UINT64_C(0x203290378)};
 static const uint64_t selectors[]={UINT64_C(0x2032900c8),UINT64_C(0x2032903a0)};
 for(size_t i=0;i<N(widths);i++){
  edit(offset(widths[i],4),0x52801000); /* 4096 threads / 32 = 128 threadgroups */
  uint64_t site=selectors[i];
  int64_t pages=((int64_t)(selector&~UINT64_C(4095))-(int64_t)(site&~UINT64_C(4095)))/4096;
  if(pages<-(1<<20)||pages>=(1<<20))die("Pride selector ADRP out of range");
  uint32_t pagebits=(uint32_t)pages&0x1fffff;
  edit(offset(site,4),0x90000009u|((pagebits&3)<<29)|((pagebits>>2)<<5));
  edit(offset(site+4,4),0x91000121u|((uint32_t)(selector&4095)<<10));
 }
 printf("PridePoster: both initialization and simulation dispatches -> 128 groups x 32 threads using A9-supported dispatchThreadgroups\n");
}
