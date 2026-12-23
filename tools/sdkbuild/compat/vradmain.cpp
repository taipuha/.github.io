// VRAD expects the global CommandLine to be created by the host
// (when used as a DLL). Create it here in our own main().
#include "tier0/icommandline.h"

int VRAD_Main(int argc, char **argv);

int main(int argc, char **argv)
{
	CommandLine()->CreateCmdLine(argc, argv);
	return VRAD_Main(argc, argv);
}
