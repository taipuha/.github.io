// Minimal filesystem_stdio replacement for Source SDK 2013 tools on Linux.
// Implements the subset of IFileSystem that vbsp/vvis/vrad actually use over
// plain directories (no VPK/Steam), everything else is a harmless stub.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <stdarg.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <dirent.h>
#include <unistd.h>
#include <errno.h>
#include <string>
#include <vector>
#include <map>
static bool MinFSDebug() { static int v = -1; if (v < 0) v = getenv("MINFS_DEBUG") ? 1 : 0; return v; }

#include "tier0/basetypes.h"
#include "tier0/dbg.h"
#include "interface.h"
#include "tier1/utlbuffer.h"
#include "filesystem.h"

struct MinFSHandle
{
	FILE *fp;
};

struct MinFSSearchEntry
{
	std::string path; // normalized, no trailing '/'
	std::string id;
};

struct MinFSFindState
{
	DIR *dp;
	std::string dir;
	std::string pattern;
	std::string lastName;
	bool lastIsDir;
};

static void FixSlashes(char *p)
{
	for (; *p; ++p)
		if (*p == '\\') *p = '/';
}

static std::string NormalizeDir(const char *pPath)
{
	char buf[1024];
	strncpy(buf, pPath ? pPath : "", sizeof(buf) - 1);
	buf[sizeof(buf) - 1] = '\0';
	FixSlashes(buf);
	// strip trailing slashes (keep "/")
	size_t len = strlen(buf);
	while (len > 1 && buf[len - 1] == '/') buf[--len] = '\0';
	return std::string(buf);
}

static bool StatPath(const std::string &full, struct stat *st)
{
	return ::stat(full.c_str(), st) == 0;
}

static bool IsRegularFile(const std::string &full)
{
	struct stat st;
	return StatPath(full, &st) && !S_ISDIR(st.st_mode);
}

static bool IsDirPath(const std::string &full)
{
	struct stat st;
	return StatPath(full, &st) && S_ISDIR(st.st_mode);
}

static std::string JoinPath(const std::string &dir, const char *file)
{
	char buf[1024];
	strncpy(buf, file, sizeof(buf) - 1);
	buf[sizeof(buf) - 1] = '\0';
	FixSlashes(buf);
	if (dir.empty())
		return std::string(buf);
	if (buf[0] == '/')
		return std::string(buf);
	std::string r = dir;
	if (!r.empty() && r[r.size() - 1] != '/') r += '/';
	r += buf;
	return r;
}

static void MkDirsForFile(const std::string &fullPath)
{
	char buf[1024];
	strncpy(buf, fullPath.c_str(), sizeof(buf) - 1);
	buf[sizeof(buf) - 1] = '\0';
	char *slash = strrchr(buf, '/');
	if (!slash) return;
	*slash = '\0';
	if (buf[0] == '\0') return;
	// mkdir -p
	for (char *p = buf + 1; *p; ++p)
	{
		if (*p == '/')
		{
			*p = '\0';
			mkdir(buf, 0777);
			*p = '/';
		}
	}
	mkdir(buf, 0777);
}

static bool WildcardMatch(const char *pat, const char *str)
{
	// iterative glob with '*' only
	const char *star = NULL, *ss = NULL;
	while (*str)
	{
		if (*pat == '*')
		{
			star = pat++;
			ss = str;
		}
		else if (*pat == *str)
		{
			pat++; str++;
		}
		else if (star)
		{
			pat = star + 1;
			str = ++ss;
		}
		else
		{
			return false;
		}
	}
	while (*pat == '*') pat++;
	return *pat == '\0';
}

class CMinFileSystem : public IFileSystem
{
public:
	// IAppSystem
	virtual bool Connect( CreateInterfaceFn factory ) { (void)factory; return true; }
	virtual void Disconnect() {}
	virtual void *QueryInterface( const char *pInterfaceName )
	{
		if (!pInterfaceName) return NULL;
		if (!strcasecmp(pInterfaceName, FILESYSTEM_INTERFACE_VERSION) ||
			!strcasecmp(pInterfaceName, BASEFILESYSTEM_INTERFACE_VERSION))
			return (IFileSystem *)this;
		return NULL;
	}
	virtual InitReturnVal_t Init() { return INIT_OK; }
	virtual void Shutdown() {}

#include "/tmp/minfs_methods.inc"

	// helpers
	bool ResolvePath( const char *pFileName, const char *pPathID, std::string &outFull ) const
	{
		if (!pFileName) return false;
		char buf[1024];
		strncpy(buf, pFileName, sizeof(buf) - 1);
		buf[sizeof(buf) - 1] = '\0';
		FixSlashes(buf);
		// absolute or cwd-existing path wins
		if (buf[0] == '/' && IsRegularFile(buf)) { outFull = buf; return true; }
		for (size_t i = 0; i < m_SearchPaths.size(); ++i)
		{
			const MinFSSearchEntry &e = m_SearchPaths[i];
			if (pPathID && strcasecmp(e.id.c_str(), pPathID) != 0) continue;
			std::string full = JoinPath(e.path, buf);
			if (IsRegularFile(full)) { outFull = full; return true; }
		}
		if (buf[0] != '/' && IsRegularFile(buf)) { outFull = buf; return true; }
		return false;
	}

	bool ResolveDirOrFile( const char *pFileName, const char *pPathID, std::string &outFull ) const
	{
		if (!pFileName) return false;
		char buf[1024];
		strncpy(buf, pFileName, sizeof(buf) - 1);
		buf[sizeof(buf) - 1] = '\0';
		FixSlashes(buf);
		struct stat st;
		if (::stat(buf, &st) == 0) { outFull = buf; return true; }
		for (size_t i = 0; i < m_SearchPaths.size(); ++i)
		{
			const MinFSSearchEntry &e = m_SearchPaths[i];
			if (pPathID && strcasecmp(e.id.c_str(), pPathID) != 0) continue;
			std::string full = JoinPath(e.path, buf);
			if (::stat(full.c_str(), &st) == 0) { outFull = full; return true; }
		}
		return false;
	}

	MinFSFindState *FindStateFromHandle( FileFindHandle_t handle ) const
	{
		std::map<FileFindHandle_t, MinFSFindState *>::const_iterator it = g_FindStates.find(handle);
		return it == g_FindStates.end() ? NULL : it->second;
	}

private:
	std::vector<MinFSSearchEntry> m_SearchPaths;
	mutable std::map<FileFindHandle_t, MinFSFindState *> g_FindStates;
};

// ----------------------------------------------------------------------------------
// Real implementations
// ----------------------------------------------------------------------------------

int CMinFileSystem::Read( void* pOutput, int size, FileHandle_t file )
{
	MinFSHandle *h = (MinFSHandle *)file;
	if (!h || !h->fp) return 0;
	return (int)fread(pOutput, 1, size, h->fp);
}

int CMinFileSystem::Write( void const* pInput, int size, FileHandle_t file )
{
	MinFSHandle *h = (MinFSHandle *)file;
	if (!h || !h->fp) return 0;
	return (int)fwrite(pInput, 1, size, h->fp);
}

FileHandle_t CMinFileSystem::Open( const char *pFileName, const char *pOptions, const char *pathID )
{
	if (!pFileName || !pOptions) return NULL;
	bool bWrite = strchr(pOptions, 'w') || strchr(pOptions, 'a') || strchr(pOptions, '+');
	std::string full;
	if (bWrite)
	{
		// write to the path as given (cwd-relative or absolute), creating parents
		char buf[1024];
		strncpy(buf, pFileName, sizeof(buf) - 1);
		buf[sizeof(buf) - 1] = '\0';
		FixSlashes(buf);
		full = buf;
		MkDirsForFile(full);
	}
	else
	{
		if (!ResolvePath(pFileName, pathID, full))
			return NULL;
	}
	if (MinFSDebug()) fprintf(stderr, "[minfs] Open('%s','%s','%s') -> '%s'\n", pFileName, pOptions, pathID ? pathID : "-", full.c_str());
	FILE *fp = fopen(full.c_str(), pOptions);
	if (!fp) return NULL;
	MinFSHandle *h = new MinFSHandle;
	h->fp = fp;
	return h;
}

void CMinFileSystem::Close( FileHandle_t file )
{
	MinFSHandle *h = (MinFSHandle *)file;
	if (MinFSDebug()) fprintf(stderr, "[minfs] Close(%p)\n", (void *)h);
	if (!h) return;
	if (h->fp) fclose(h->fp);
	delete h;
}

void CMinFileSystem::Seek( FileHandle_t file, int pos, FileSystemSeek_t seekType )
{
	MinFSHandle *h = (MinFSHandle *)file;
	if (!h || !h->fp) return;
	int whence = SEEK_SET;
	if (seekType == FILESYSTEM_SEEK_CURRENT) whence = SEEK_CUR;
	else if (seekType == FILESYSTEM_SEEK_TAIL) whence = SEEK_END;
	fseek(h->fp, pos, whence);
}

unsigned int CMinFileSystem::Tell( FileHandle_t file )
{
	MinFSHandle *h = (MinFSHandle *)file;
	if (!h || !h->fp) return 0;
	long t = ftell(h->fp);
	return t < 0 ? 0 : (unsigned int)t;
}

unsigned int CMinFileSystem::Size( FileHandle_t file )
{
	MinFSHandle *h = (MinFSHandle *)file;
	if (!h || !h->fp) return 0;
	long cur = ftell(h->fp);
	fseek(h->fp, 0, SEEK_END);
	long sz = ftell(h->fp);
	fseek(h->fp, cur, SEEK_SET);
	return sz < 0 ? 0 : (unsigned int)sz;
}

unsigned int CMinFileSystem::Size( const char *pFileName, const char *pPathID )
{
	std::string full;
	if (!ResolvePath(pFileName, pPathID, full)) return 0;
	struct stat st;
	if (::stat(full.c_str(), &st) != 0) return 0;
	return (unsigned int)st.st_size;
}

void CMinFileSystem::Flush( FileHandle_t file )
{
	MinFSHandle *h = (MinFSHandle *)file;
	if (h && h->fp) fflush(h->fp);
}

bool CMinFileSystem::Precache( const char *pFileName, const char *pPathID )
{
	return FileExists(pFileName, pPathID);
}

bool CMinFileSystem::FileExists( const char *pFileName, const char *pPathID )
{
	std::string full;
	return ResolvePath(pFileName, pPathID, full);
}

bool CMinFileSystem::IsFileWritable( char const *pFileName, const char *pPathID )
{
	std::string full;
	if (ResolvePath(pFileName, pPathID, full))
		return access(full.c_str(), W_OK) == 0;
	// not existing yet: writable if its directory is
	char buf[1024];
	strncpy(buf, pFileName ? pFileName : "", sizeof(buf) - 1);
	buf[sizeof(buf) - 1] = '\0';
	FixSlashes(buf);
	char *slash = strrchr(buf, '/');
	if (slash) *slash = '\0';
	else strcpy(buf, ".");
	return access(buf, W_OK) == 0;
}

bool CMinFileSystem::SetFileWritable( char const *pFileName, bool writable, const char *pPathID )
{
	std::string full;
	if (!ResolvePath(pFileName, pPathID, full)) return false;
	return chmod(full.c_str(), writable ? 0644 : 0444) == 0;
}

long CMinFileSystem::GetFileTime( const char *pFileName, const char *pPathID )
{
	std::string full;
	if (!ResolvePath(pFileName, pPathID, full)) return 0;
	struct stat st;
	if (::stat(full.c_str(), &st) != 0) return 0;
	return (long)st.st_mtime;
}

bool CMinFileSystem::ReadFile( const char *pFileName, const char *pPath, CUtlBuffer &buf, int nMaxBytes, int nStartingByte, FSAllocFunc_t pfnAlloc )
{
	(void)pfnAlloc;
	std::string full;
	if (MinFSDebug()) fprintf(stderr, "[minfs] ReadFile('%s','%s')\n", pFileName, pPath ? pPath : "-");
	if (!ResolvePath(pFileName, pPath, full)) return false;
	FILE *fp = fopen(full.c_str(), "rb");
	if (!fp) return false;
	if (nStartingByte > 0) fseek(fp, nStartingByte, SEEK_SET);
	buf.Clear();
	char chunk[8192];
	int total = 0;
	for (;;)
	{
		int want = sizeof(chunk);
		if (nMaxBytes > 0)
		{
			int remain = nMaxBytes - total;
			if (remain <= 0) break;
			if (want > remain) want = remain;
		}
		int got = (int)fread(chunk, 1, want, fp);
		if (got <= 0) break;
		buf.Put(chunk, got);
		total += got;
		if (got < want) break;
	}
	fclose(fp);
	return true;
}

bool CMinFileSystem::WriteFile( const char *pFileName, const char *pPath, CUtlBuffer &buf )
{
	(void)pPath;
	char b2[1024];
	strncpy(b2, pFileName ? pFileName : "", sizeof(b2) - 1);
	b2[sizeof(b2) - 1] = '\0';
	FixSlashes(b2);
	if (MinFSDebug()) fprintf(stderr, "[minfs] WriteFile('%s')\n", b2);
	MkDirsForFile(b2);
	FILE *fp = fopen(b2, "wb");
	if (!fp) return false;
	if (buf.TellPut()) fwrite(buf.Base(), 1, buf.TellPut(), fp);
	fclose(fp);
	return true;
}

void CMinFileSystem::AddSearchPath( const char *pPath, const char *pathID, SearchPathAdd_t addType )
{
	if (!pPath) return;
	MinFSSearchEntry e;
	std::string norm = NormalizeDir(pPath);
	// absolute-ize relative search roots against cwd so later joins work after chdir
	if (!norm.empty() && norm[0] != '/')
	{
		char cwd[512];
		if (getcwd(cwd, sizeof(cwd)))
			e.path = std::string(cwd) + "/" + norm;
		else
			e.path = norm;
	}
	else
	{
		e.path = norm;
	}
	e.id = pathID ? pathID : "";
	if (addType == PATH_ADD_TO_HEAD)
		m_SearchPaths.insert(m_SearchPaths.begin(), e);
	else
		m_SearchPaths.push_back(e);
	if (MinFSDebug()) fprintf(stderr, "[minfs] AddSearchPath('%s','%s')\n", e.path.c_str(), e.id.c_str());
}

bool CMinFileSystem::RemoveSearchPath( const char *pPath, const char *pathID )
{
	std::string norm = NormalizeDir(pPath);
	for (size_t i = 0; i < m_SearchPaths.size(); ++i)
	{
		if (m_SearchPaths[i].path == norm && (!pathID || !strcasecmp(m_SearchPaths[i].id.c_str(), pathID)))
		{
			m_SearchPaths.erase(m_SearchPaths.begin() + i);
			return true;
		}
	}
	return false;
}

void CMinFileSystem::RemoveAllSearchPaths( void )
{
	m_SearchPaths.clear();
}

void CMinFileSystem::RemoveSearchPaths( const char *szPathID )
{
	std::vector<MinFSSearchEntry> keep;
	for (size_t i = 0; i < m_SearchPaths.size(); ++i)
	{
		if (!szPathID || strcasecmp(m_SearchPaths[i].id.c_str(), szPathID) != 0)
			keep.push_back(m_SearchPaths[i]);
	}
	m_SearchPaths.swap(keep);
}

int CMinFileSystem::GetSearchPath( const char *pathID, bool bGetPackFiles, OUT_Z_CAP(maxLenInChars) char *pDest, int maxLenInChars )
{
	(void)bGetPackFiles;
	if (!pDest || maxLenInChars <= 0) return 0;
	pDest[0] = '\0';
	int len = 0;
	for (size_t i = 0; i < m_SearchPaths.size(); ++i)
	{
		if (pathID && strcasecmp(m_SearchPaths[i].id.c_str(), pathID) != 0) continue;
		const char *p = m_SearchPaths[i].path.c_str();
		int plen = (int)strlen(p);
		if (len > 0)
		{
			if (len < maxLenInChars - 1) pDest[len++] = ';';
			pDest[len] = '\0';
		}
		if (len + plen >= maxLenInChars) plen = maxLenInChars - len - 1;
		if (plen > 0)
		{
			memcpy(pDest + len, p, plen);
			len += plen;
			pDest[len] = '\0';
		}
	}
	return len;
}

const char *CMinFileSystem::RelativePathToFullPath( const char *pFileName, const char *pPathID, OUT_Z_CAP(maxLenInChars) char *pDest, int maxLenInChars, PathTypeFilter_t pathFilter, PathTypeQuery_t *pPathType )
{
	(void)pathFilter;
	std::string full;
	bool found = ResolveDirOrFile(pFileName, pPathID, full);
	if (!found)
	{
		// return the joined first match candidate so callers still get a path
		if (pFileName)
		{
			char buf[1024];
			strncpy(buf, pFileName, sizeof(buf) - 1);
			buf[sizeof(buf) - 1] = '\0';
			FixSlashes(buf);
			if (buf[0] == '/')
				full = buf;
			else if (!m_SearchPaths.empty())
				full = JoinPath(m_SearchPaths[0].path, buf);
			else
				full = buf;
		}
	}
	if (pPathType)
	{
		*pPathType = PATH_IS_NORMAL;
	}
	if (!pDest || maxLenInChars <= 0) return NULL;
	strncpy(pDest, full.c_str(), maxLenInChars - 1);
	pDest[maxLenInChars - 1] = '\0';
	return pDest;
}

const char *CMinFileSystem::GetLocalPath( const char *pFileName, OUT_Z_CAP(maxLenInChars) char *pDest, int maxLenInChars )
{
	return RelativePathToFullPath(pFileName, NULL, pDest, maxLenInChars, FILTER_NONE, NULL);
}

bool CMinFileSystem::FullPathToRelativePath( const char *pFullpath, OUT_Z_CAP(maxLenInChars) char *pDest, int maxLenInChars )
{
	return FullPathToRelativePathEx(pFullpath, NULL, pDest, maxLenInChars);
}

bool CMinFileSystem::FullPathToRelativePathEx( const char *pFullpath, const char *pPathId, OUT_Z_CAP(maxLenInChars) char *pDest, int maxLenInChars )
{
	if (!pFullpath || !pDest || maxLenInChars <= 0) return false;
	char buf[1024];
	strncpy(buf, pFullpath, sizeof(buf) - 1);
	buf[sizeof(buf) - 1] = '\0';
	FixSlashes(buf);
	for (size_t i = 0; i < m_SearchPaths.size(); ++i)
	{
		if (pPathId && strcasecmp(m_SearchPaths[i].id.c_str(), pPathId) != 0) continue;
		const std::string &root = m_SearchPaths[i].path;
		size_t rl = root.size();
		if (rl > 0 && strncasecmp(buf, root.c_str(), rl) == 0 && (buf[rl] == '/' || buf[rl] == '\0'))
		{
			const char *rel = buf + rl;
			while (*rel == '/') rel++;
			strncpy(pDest, rel, maxLenInChars - 1);
			pDest[maxLenInChars - 1] = '\0';
			return true;
		}
	}
	strncpy(pDest, buf, maxLenInChars - 1);
	pDest[maxLenInChars - 1] = '\0';
	return false;
}

void CMinFileSystem::RemoveFile( char const* pRelativePath, const char *pathID )
{
	std::string full;
	if (ResolvePath(pRelativePath, pathID, full))
		unlink(full.c_str());
}

bool CMinFileSystem::RenameFile( char const *pOldPath, char const *pNewPath, const char *pathID )
{
	std::string oldFull;
	if (!ResolvePath(pOldPath, pathID, oldFull)) return false;
	char buf[1024];
	strncpy(buf, pNewPath ? pNewPath : "", sizeof(buf) - 1);
	buf[sizeof(buf) - 1] = '\0';
	FixSlashes(buf);
	MkDirsForFile(buf);
	return rename(oldFull.c_str(), buf) == 0;
}

void CMinFileSystem::CreateDirHierarchy( const char *path, const char *pathID )
{
	(void)pathID;
	if (!path) return;
	std::string full;
	char buf[1024];
	strncpy(buf, path, sizeof(buf) - 1);
	buf[sizeof(buf) - 1] = '\0';
	FixSlashes(buf);
	if (buf[0] == '/')
		full = buf;
	else if (ResolveDirOrFile(path, pathID, full))
		;
	else if (!m_SearchPaths.empty())
		full = JoinPath(m_SearchPaths[0].path, buf);
	else
		full = buf;
	// mkdir -p
	char tmp[1024];
	strncpy(tmp, full.c_str(), sizeof(tmp) - 1);
	tmp[sizeof(tmp) - 1] = '\0';
	for (char *p = tmp + 1; *p; ++p)
	{
		if (*p == '/')
		{
			*p = '\0';
			mkdir(tmp, 0777);
			*p = '/';
		}
	}
	mkdir(tmp, 0777);
}

bool CMinFileSystem::IsDirectory( const char *pFileName, const char *pathID )
{
	std::string full;
	return ResolveDirOrFile(pFileName, pathID, full) && IsDirPath(full);
}

bool CMinFileSystem::IsOk( FileHandle_t file )
{
	MinFSHandle *h = (MinFSHandle *)file;
	return h && h->fp && !ferror(h->fp);
}

bool CMinFileSystem::EndOfFile( FileHandle_t file )
{
	MinFSHandle *h = (MinFSHandle *)file;
	if (!h || !h->fp) return true;
	return feof(h->fp) != 0;
}

char *CMinFileSystem::ReadLine( char *pOutput, int maxChars, FileHandle_t file )
{
	MinFSHandle *h = (MinFSHandle *)file;
	if (!h || !h->fp || !pOutput) return NULL;
	return fgets(pOutput, maxChars, h->fp);
}

int CMinFileSystem::FPrintf( FileHandle_t file, PRINTF_FORMAT_STRING const char *pFormat, ... )
{
	MinFSHandle *h = (MinFSHandle *)file;
	if (!h || !h->fp) return 0;
	va_list args;
	va_start(args, pFormat);
	int n = vfprintf(h->fp, pFormat, args);
	va_end(args);
	return n;
}

const char *CMinFileSystem::FindFirst( const char *pWildCard, FileFindHandle_t *pHandle )
{
	if (!pWildCard || !pHandle) return NULL;
	char buf[1024];
	strncpy(buf, pWildCard, sizeof(buf) - 1);
	buf[sizeof(buf) - 1] = '\0';
	FixSlashes(buf);
	std::string wild = buf;
	std::string dirPart = ".";
	std::string pat = wild;
	char *slash = strrchr(buf, '/');
	if (slash)
	{
		*slash = '\0';
		dirPart = buf[0] ? buf : "/";
		pat = slash + 1;
	}
	// resolve dir against search paths if not a real dir
	std::string realDir = dirPart;
	struct stat st;
	if (::stat(realDir.c_str(), &st) != 0 || !S_ISDIR(st.st_mode))
	{
		std::string resolved;
		if (ResolveDirOrFile(dirPart.c_str(), NULL, resolved) && IsDirPath(resolved))
			realDir = resolved;
	}
	if (MinFSDebug()) fprintf(stderr, "[minfs] FindFirst('%s') dir='%s' pat='%s'\n", pWildCard, realDir.c_str(), pat.c_str());
	DIR *dp = opendir(realDir.c_str());
	if (!dp) { *pHandle = 0; return NULL; }
	MinFSFindState *state = new MinFSFindState;
	state->dp = dp;
	state->dir = realDir;
	state->pattern = pat;
	state->lastIsDir = false;
	static int s_nNextFindId = 1;
	int id = s_nNextFindId++;
	g_FindStates[id] = state;
	*pHandle = id;
	return FindNext(id);
}

const char *CMinFileSystem::FindNext( FileFindHandle_t handle )
{
	MinFSFindState *state = FindStateFromHandle(handle);
	if (!state || !state->dp) return NULL;
	struct dirent *ep;
	while ((ep = readdir(state->dp)) != NULL)
	{
		if (!strcmp(ep->d_name, ".") || !strcmp(ep->d_name, "..")) continue;
		if (!WildcardMatch(state->pattern.c_str(), ep->d_name)) continue;
		state->lastName = ep->d_name;
		std::string full = JoinPath(state->dir, ep->d_name);
		state->lastIsDir = IsDirPath(full);
		return state->lastName.c_str();
	}
	return NULL;
}

bool CMinFileSystem::FindIsDirectory( FileFindHandle_t handle )
{
	MinFSFindState *state = FindStateFromHandle(handle);
	return state && state->lastIsDir;
}

void CMinFileSystem::FindClose( FileFindHandle_t handle )
{
	MinFSFindState *state = FindStateFromHandle(handle);
	if (!state) return;
	g_FindStates.erase(handle);
	if (state->dp) closedir(state->dp);
	delete state;
}

void CMinFileSystem::PrintSearchPaths( void )
{
	for (size_t i = 0; i < m_SearchPaths.size(); ++i)
		printf("[%s] %s\n", m_SearchPaths[i].id.c_str(), m_SearchPaths[i].path.c_str());
	fflush(stdout);
}

// ----------------------------------------------------------------------------------
// Module export
// ----------------------------------------------------------------------------------

static CMinFileSystem g_MinFileSystem;

extern "C" void *CreateInterface( const char *pName, int *pReturnCode )
{
	if (pReturnCode) *pReturnCode = IFACE_FAILED;
	if (!pName) return NULL;
	if (!strcasecmp(pName, FILESYSTEM_INTERFACE_VERSION) ||
		!strcasecmp(pName, BASEFILESYSTEM_INTERFACE_VERSION))
	{
		if (pReturnCode) *pReturnCode = IFACE_OK;
		return (IFileSystem *)&g_MinFileSystem;
	}
	return NULL;
}
