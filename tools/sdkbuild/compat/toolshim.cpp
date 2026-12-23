// Shim TU for Linux SDK tools build: collects small stubs for symbols
// that are normally provided by Windows-only parts of the SDK.
// (Filled iteratively as undefined symbols appear.)

// Stub: minidump handling not needed for batch tool runs.
void SetupDefaultToolsMinidumpHandler() {}

void EnableFullMinidumps(bool bEnable) { (void)bEnable; }
