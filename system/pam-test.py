#!/usr/bin/python3 -I
# Caelestia Session Flow: checks a PAM service the way the lock screen uses it.
# Asks for your password twice: first type a WRONG one, then your real one.
import ctypes, ctypes.util, getpass, os, sys, time

libpam = ctypes.CDLL(ctypes.util.find_library("pam"))
class Msg(ctypes.Structure): _fields_ = [("style", ctypes.c_int), ("msg", ctypes.c_char_p)]
class Resp(ctypes.Structure): _fields_ = [("resp", ctypes.c_void_p), ("code", ctypes.c_int)]
CONV = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_int, ctypes.POINTER(ctypes.POINTER(Msg)), ctypes.POINTER(ctypes.POINTER(Resp)), ctypes.c_void_p)
class Conv(ctypes.Structure): _fields_ = [("conv", CONV), ("data", ctypes.c_void_p)]
libc = ctypes.CDLL(ctypes.util.find_library("c"))
libc.calloc.restype = ctypes.c_void_p
libc.strdup.restype = ctypes.c_void_p
libc.strdup.argtypes = [ctypes.c_char_p]

def check(service, password):
    def conv(n, msgs, resp, _):
        arr = libc.calloc(n, ctypes.sizeof(Resp))
        r = ctypes.cast(arr, ctypes.POINTER(Resp))
        for i in range(n):
            if msgs[i].contents.style in (1, 2):  # echo off / on
                r[i].resp = libc.strdup(password.encode())
        resp[0] = r
        return 0
    c = Conv(CONV(conv), None)
    h = ctypes.c_void_p()
    libpam.pam_start(service.encode(), getpass.getuser().encode(), ctypes.byref(c), ctypes.byref(h))
    rc = libpam.pam_authenticate(h, 0)
    libpam.pam_end(h, rc)
    return rc

service = sys.argv[1] if len(sys.argv) > 1 else "csf-pamtest"
marker = f"/run/user/{os.getuid()}/caelestia-session-flow/kwallet-unlock-ran"
def ran_after(t):
    try: return os.path.getmtime(marker) >= t
    except OSError: return False

t = time.time(); rc = check(service, getpass.getpass("1/2  type a WRONG password: "))
print("   rejected:", "yes" if rc != 0 else "NO (problem!)", "| wallet hook ran:", "NO (good)" if not ran_after(t) else "yes (problem!)")
time.sleep(2.5)  # PAM's failure delay
t = time.time(); rc = check(service, getpass.getpass("2/2  type your REAL password: "))
time.sleep(0.5)
print("   accepted:", "yes" if rc == 0 else "NO (problem!)", "| wallet hook ran:", "yes (good)" if ran_after(t) else "NO (problem!)")
