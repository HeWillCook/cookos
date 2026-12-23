import sys,time,numpy as np,numba as nb;from grade import *
@nb.njit(fastmath=True)
def step(k,x,y,z,dt):
    if k==0: # aizawa
        a,b,c,d,e,f=.95,.7,.6,3.5,.25,.1
        return x+dt*((z-b)*x-d*y),y+dt*(d*x+(z-b)*y),z+dt*(c+a*z-z**3/3-(x*x+y*y)*(1+e*z)+f*z*x**3)
    if k==1: # thomas
        b=.19;return x+dt*(np.sin(y)-b*x),y+dt*(np.sin(z)-b*y),z+dt*(np.sin(x)-b*z)
    if k==2: # halvorsen
        a=1.89;return x+dt*(-a*x-4*y-4*z-y*y),y+dt*(-a*y-4*z-4*x-z*z),z+dt*(-a*z-4*x-4*y-x*x)
    if k==3: # dadras
        return x+dt*(y-3*x+2.7*y*z),y+dt*(1.7*y-x*z+z),z+dt*(2*x*y-9*z)
    # lorenz
    return x+dt*10*(y-x),y+dt*(x*(28-z)-y),z+dt*(x*y-8/3*z)
@nb.njit(fastmath=True,parallel=True)
def run(k,W,H,n,seeds,R,cen,scale,dt,focus,ap,ox,oy,dist,cols,T):
    B=np.zeros((T,H,W,3),np.float32)
    for t in nb.prange(T):
        np.random.seed(seeds+t)
        for s in range(n//4000):
            x,y,z=np.random.normal(0,.4)+cen[0]*.3+.1,np.random.normal(0,.4)+.1,np.random.normal(0,.4)+cen[2]*.3
            for i in range(600): x,y,z=step(k,x,y,z,dt)
            if not(abs(x)<1e3 and abs(y)<1e3): continue
            for i in range(4000):
                xo,yo,zo=x,y,z
                x,y,z=step(k,x,y,z,dt); u=np.random.random()
                px,py,pz=xo+(x-xo)*u-cen[0],yo+(y-yo)*u-cen[1],zo+(z-zo)*u-cen[2]
                sp=np.sqrt((x-xo)**2+(y-yo)**2+(z-zo)**2)/dt/scale
                X=R[0,0]*px+R[0,1]*py+R[0,2]*pz;Y=R[1,0]*px+R[1,1]*py+R[1,2]*pz;Z=(R[2,0]*px+R[2,1]*py+R[2,2]*pz)/scale
                d=dist+Z
                if d<.3: continue
                coc=ap*abs(Z-focus)/d; a=np.random.random()*6.2831853;r=np.sqrt(np.random.random())*coc
                sx=int((ox+(X/scale/d*dist+r*np.cos(a)))*H+W*.5);sy=int((oy-(Y/scale/d*dist+r*np.sin(a)))*H+H*.5)
                if 0<=sx<W and 0<=sy<H:
                    q=min(max(cols[4,0]+cols[4,1]*X/scale+cols[4,2]*Y/scale+.18*Z,0),.9999)*3;j=int(q);q-=j
                    for c in range(3):B[t,sy,sx,c]+=cols[j,c]*(1-q)+cols[j+1,c]*q
    return B.sum(0) if False else B
def rot(a,b,c):
    ca,sa,cb,sb,cc,sc=np.cos(a),np.sin(a),np.cos(b),np.sin(b),np.cos(c),np.sin(c)
    return np.array([[cc,-sc,0],[sc,cc,0],[0,0,1]])@np.array([[1,0,0],[0,ca,-sa],[0,sa,ca]])@np.array([[cb,0,sb],[0,1,0],[-sb,0,cb]])
CF={'aizawa':(0,(0,0,.65),3.1,.01,(1.15,.5,.25),(.5,.35,-.5)),'thomas':(1,(0,0,0),8.6,.05,(.62,.78,0),(.5,.5,-.35)),
'halvorsen':(2,(-3.2,-3.2,-3.2),17.,.004,(.6,.8,.3),(.45,.45,-.4)),'dadras':(3,(0,0,0),18.,.005,(.35,.6,.1),(.42,.5,-.45))}
def make(name,W,H,N,T=8,focus=-.05,ap=.02,ox=0,oy=0,zoomf=1.,ang=None):
    k,cen,sc,dt,an,cm=CF[name];an=ang or an
    cols=np.array([lin('#2350d8')*1.3,lin('#5fb4ff')*.9,lin('#ff4a38')*1.5,lin('#ffc9a0')*1.6,cm],np.float32)
    B=run(k,W,H,N//T,7,rot(*an),np.array(cen,float),sc/zoomf,dt,focus,ap,ox,oy,2.2,cols,T)
    return B.sum(0)/N*W*H
def tone(b,g=.42,k=.22): 
    l=b.mean(-1,keepdims=True);return b/np.maximum(l,1e-6)*np.power(l*k,g*1.6)
if __name__=='__main__':
    sh=[]
    for n in CF:
        t=time.time();b=make(n,960,621,30_000_000);print(n,time.time()-t);grade(tone(b),f'out/att_{n}.png',exposure=.8,bloom=.05)
