/* Experimental workaround for switcher cards missing clock/date on SE 20G81.
 * This does not establish the root cause of the native live-overlay failure.
 * Include header/complications in the two full-quality switcher snapshots.
 * Gallery, editing, floating-only snapshots and actual lockscreen are unchanged.
 * The native persistence key includes the header bit, so it requests new files.
 * Explicit opt-in only; hardware validation must check for duplicate overlays.
 */
static void preview_switcher_headers(Image im) {
 static const unsigned char uuid[]={0x53,0x46,0x4a,0xc1,0xa9,0x2f,0x30,0xdf,0x9f,0xab,0xdd,0xe4,0x58,0x18,0x44,0xb7};
 static const uint32_t locked[]={
  0xa9bf7bfd,0x910003fd,0xf00f07e8,0xf9477d00,0x94920ef8,
  0x900f0828,0xf941a906,0xd0106c08,0xf9451108,0x6d400500,
  0x52800002,0x52800003,0x52800044,0x52800005,0x9403e33c,
  0x90112568,0xf9417901,0xf9017900,0xa8c17bfd,0x14920f3d
 };
 static const uint32_t unlocked[]={
  0xa9bf7bfd,0x910003fd,0xf00f07e8,0xf9477d00,0x94920ed4,
  0x900f0828,0xf941ad06,0xd0106c08,0xf9451108,0x6d400500,
  0x52800002,0x52800003,0xd2800004,0x52800025,0x9403e318,
  0x90112568,0xf9418101,0xf9018100,0xa8c17bfd,0x14920f19
 };
 const uint64_t first=UINT64_C(0x1c01e8318),second=UINT64_C(0x1c01e83a8);
 ui_repair_uuid(uuid);
 if(first<im.va||second+sizeof(unlocked)>im.text_end)die("preview definitions outside PosterBoard");
 ui_repair_words(first,locked,N(locked));
 ui_repair_words(second,unlocked,N(unlocked));
 if(target(locked[14],first+14*4)!=target(unlocked[14],second+14*4))die("preview constructors differ");
 /* Verify that the native file-key method consults includesHeaderElements
  * and appends one of two strings. No identifier/data pointer changes. */
 static const uint32_t key[]={
  0xaa1303e0,0x9403dcb7,0xb0106c68,0x913ac108,0xb0106c69,
  0x913a4129,0x7100001f,0x9a881122,0xaa1603e0,0x9403fb77
 };
 ui_repair_words(UINT64_C(0x1c01e8f40),key,N(key));
 const uint64_t definitions[]={first,second};
 for(size_t i=0;i<N(definitions);i++){
  edit(offset(definitions[i]+10*4,4),0x52800022); /* w2 = YES: header */
  edit(offset(definitions[i]+11*4,4),0x52800023); /* w3 = YES: complications */
 }
 printf("EXPERIMENTAL PosterBoard: locked/unlocked full-quality switcher snapshots include header and complications; native lockscreen and floating snapshots unchanged\n");
}
