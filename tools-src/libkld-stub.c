/* libxnu: stand-in for Apple's libkld (the pre-kxld kext linker used by libsa in 10.4/10.5); its source is not published.
 * Every entry point reports failure, so the kernel links and boots but cannot load kexts from memory. */
long kld_load_basefile_from_memory(const char *name, char *addr, long size) { (void)name; (void)addr; (void)size; return 0; }
long kld_load_from_memory(void *hdr, const char *name, char *addr, long size, void *out, long *outsize) { (void)hdr; (void)name; (void)addr; (void)size; (void)out; (void)outsize; return 0; }
long kld_unload_all(long deallocate) { (void)deallocate; return 1; }
long kld_lookup(const char *symbol, unsigned long *value) { (void)symbol; (void)value; return 0; }
long kld_forget_symbol(const char *symbol) { (void)symbol; return 0; }
void kld_set_link_options(unsigned long opts) { (void)opts; }

void kld_address_func(unsigned long (*f)(unsigned long)) { (void)f; }
