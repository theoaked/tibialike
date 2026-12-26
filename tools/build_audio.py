"""Recria a biblioteca de sons originais. Requer numpy, scipy e soundfile.
Execute python tools/build_audio.py e importe os arquivos pelo Godot.
"""
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

OUT = Path(__file__).resolve().parents[1] / "assets/audio"
SR = 32000
rng = np.random.default_rng(4917)
rand = rng.uniform


def t(seconds):
    return np.arange(round(seconds * SR)) / SR


def osc(freq, phase=0):
    return np.sin(phase + (2*np.pi/SR) * np.cumsum(freq))


def env(x, attack, decay):
    return (1 - np.exp(-x / attack)) * np.exp(-x / decay)


def noise(x, lo=80, hi=8000, order=2):
    filt = signal.butter(order, [lo, hi], fs=SR, btype="bandpass", output="sos")
    a = signal.sosfilt(filt, rng.standard_normal(x.size))
    return a / (a.std() + 1e-9)


def mode(x, hz, decay, ratios=(1, 2.76, 4.98, 7.91), attack=.0007):
    # Ressonâncias inarmônicas de madeira, metal ou vidro.
    a = np.zeros_like(x)
    for i, ratio in enumerate(ratios):
        if hz * ratio < SR*.46:
            a += np.sin(2*np.pi*hz*ratio*x) * env(x, attack, decay/(1+.46*i)) / (1+.7*i)
    return a


def put(buf, start, src, level=1, pan=0):
    pos = round(start*SR)
    n = min(len(src), len(buf)-pos)
    if n <= 0:
        return
    part = src[:n] * level
    if buf.ndim == 2:
        part = part[:, None] * np.sqrt([1-pan, 1+pan])
    buf[pos:pos+n] += part


def room(a, tail):
    # Reflexões difusas curtas, sem reverberação nos cliques de interface.
    x = t(tail)
    ir = noise(x, 150, 4900) * env(x, .024, tail/6)
    ir[:320] = 0
    ir *= .33 / np.linalg.norm(ir)
    return np.pad(a, (0, len(ir)-1)) + signal.fftconvolve(a, ir)


def save(name, a, tail=0):
    if tail:
        a = room(a, tail)
    a = signal.sosfilt(signal.butter(2, 37, fs=SR, btype="highpass", output="sos"), a)
    a[:20] *= np.linspace(0, 1, 20)
    end = min(len(a)//4, 1300)
    a[-end:] *= np.linspace(1, 0, end)**2
    a = np.tanh(a * (1.25/np.max(abs(a))))
    # Iguala a energia nos 80 ms mais fortes e reserva folga para sobreposição.
    rms = np.sqrt(max(np.mean(v*v) for v in np.array_split(a, max(1, round(len(a)/2560)))))
    a *= min(.52 / np.max(abs(a)), .128 / rms)
    sf.write(OUT / 'fx' / (name+'.wav'), a, SR, subtype='PCM_16')


def thud(x, freq, decay=.055):
    return (osc(freq*(1+2.6*np.exp(-x/.016))) * env(x, .001, decay)
            + .47*noise(x, 130, 1150)*env(x, .0006, decay*.54)
            + .17*noise(x, 1500, 7300)*env(x, .0004, .006))


def air(x, duration, lo, hi):
    sweep = np.exp(-((x/duration-.36)/.22)**2)
    return sweep*(noise(x, lo, hi) + .27*noise(x, hi, hi*2)*sweep)


def shower(buf, count, span, kind, level=1):
    for _ in range(count):
        start = rand(0, span)
        x = t(.21)
        if kind == 'sparks':
            a = noise(x, 900, 9700)*env(x, .00035, rand(.002, .016))
        elif kind == 'drops':
            f = rand(380, 1640)
            a = osc(f*(1+.8*(1-np.exp(-x/.017))))*env(x, .001, .012)
        else:
            a = mode(x, rand(1260, 4200), rand(.017, .078), (1, 1.021, 2.56))
        put(buf, start, a, level*rand(.18, 1)*(1-.75*start/span))


def effects():
    x = t(.105)
    save('focus', mode(x, 870, .011)+.14*noise(x, 600, 3800)*env(x, .0006, .009))
    x = t(.26)
    a = mode(x, 440, .025) + .16*noise(x, 400, 3700)*env(x, .001, .016)
    put(a, .038, mode(x, 1150, .033), .53)
    save('accept', a)
    save('back', mode(x, 310, .022)+.45*air(x, .12, 500, 2400))
    for name, hz, dur in [('page', 2100, .27), ('bag', 830, .38), ('equip', 4160, .18)]:
        x = t(.48)
        a = air(x, dur, hz*.4, hz)*(.74+.26*noise(x, 19, 71))
        shower(a, 20, dur*.74, 'sparks', .56)
        put(a, dur*.71, thud(x, 195), .53)
        if name == 'equip':
            put(a, .09, mode(x, 834, .06), 1.6)
        save(name, a)
    x = t(.72)
    a = thud(x, 108)
    put(a, .105, mode(x, 612, .08))
    put(a, .14, osc(319 + 75*np.sin(x*9) + 6*np.sin(x*221))*noise(x, 6, 29)*env(x, .042, .1), .53)
    put(a, .38, thud(x, 87), .85)
    save('chest', a, .27)
    a = mode(x, 1867, .08)
    put(a, .046, mode(x, 2447, .063), .7)
    put(a, .089, mode(x, 1875, .06), .35)
    save('coin', a[:14400])
    a = mode(x, 907, .09)
    shower(a, 9, .33, 'drops', .88)
    save('potion', a[:15040])
    a = air(x, .33, 185, 1250)
    put(a, .09, mode(x, 932, .23), 1.6)
    shower(a, 32, .59, 'glass', .89)
    save('reward', a, .55)
    save('level', a + 1.12*mode(x, 362, .26) + air(x, .65, 400, 3000)*.44, .84)

    x = t(.55)
    save('swing', air(x, .23, 175, 1640) + 1.18*osc(710*np.exp(-x*9))*env(x,.037,.055))
    save('heavy', air(x, .36, 96, 790)+.36*air(x, .21, 800, 3350)+1.3*osc(360*np.exp(-x*8))*env(x,.04,.07))
    save('fist', air(x, .138, 120, 1080))
    save('hit', thud(x, 104)+.43*noise(x, 280, 2900)*env(x, .001, .038), .16)
    save('hurt', thud(x, 69, .111)+.37*noise(x, 240, 860)*env(x, .009, .09), .31)
    save('metal', thud(x, 145)+mode(x, 743, .123)+.6*mode(x, 1291, .092), .27)
    a = noise(x, 710, 5350)*env(x,.001,.016)+.43*air(x,.32,780,4600)
    for f in (126, 251, 505, 762):
        a += .32*osc(f*(1+.25*np.exp(-x/.021)))*env(x,.0005,.043)
    save('bow', a)
    a = np.zeros_like(x)
    for i in range(4):
        put(a, i*.075, air(x, .19, 450, 3400)+thud(x, 257, .023))
    save('volley', a)
    a = thud(x, 90)+.5*air(x,.2,220,790)
    put(a, .101, thud(x, 68, .068))
    save('fall', a, .24)

    x = t(1.22)
    a = thud(x, 67,.17)+noise(x, 60, 960)*env(x,.003,.153)
    shower(a, 96, .75, 'sparks', .81)
    save('fire', a, .42)
    save('meteor', a + 1.28*noise(x, 41, 177)*env(x,.006,.29), .87)
    a = air(x,.52,870,5310)*.59+mode(x,1211,.19,(1,1.009,2.42,3.19))
    shower(a, 66,.57,'glass',1.33)
    save('ice', a, .51)
    a = noise(x,85,520)*env(x,.024,.215)
    for s in (0, .033, .047, .109, .18, .193, .33):
        put(a,s,noise(x,310,8950)*env(x,.0003,.024)+thud(x,86), 1.7-3.2*s)
    save('lightning', a,.62)
    a = .7*air(x,.46,620,2400)
    for f in (612, 633, 1261):
        a += osc(f*np.exp(-x*5.9)+10*np.sin(123*x))*env(x,.009,.129)
    save('arcane',a,.39)
    a = air(x,.69,312,2980)+.68*osc(180+1048*x*x)*env(x,.069,.24)
    shower(a, 42,.77,'glass',.45)
    save('portal',a,.6)
    a = noise(x,140,1270)*env(x,.097,.209)*(.61+.39*np.sin(x*48))
    for f in (167, 174, 229):
        a += .38*osc(f*(1.5-.84*x))*env(x,.047,.259)
    save('shadow',a,.73)
    save('curse',a + .41*noise(x,1700,4750)*env(x,.013,.146),.44)
    a = noise(x,510,3800)*env(x,.07,.184)*.38
    shower(a, 44,.615,'drops',.91)
    save('poison',a,.36)
    a = mode(x,881,.31,(1,1.006,2.14,3.61), .04)+.33*air(x,.74,750,3700)
    shower(a,24,.72,'glass',.46)
    save('heal',a,.92)
    save('ward',a*.6+mode(x,486,.27)+thud(x,136),.52)
    a = air(x,.372,125,1680)
    put(a,.16,air(x,.5,290,1550))
    save('wind',a,.28)
    a = thud(x, 72,.14) + noise(x,52,250)*env(x,.05,.235)
    for i in range(28):
        put(a, rand(0,.48), thud(x,rand(170,510),.027),rand(.12,.44))
    save('earth',a,.61)
    # Rugido áspero, pulsos irregulares filtrados pelas cavidades de ressonância.
    pitch = 91+24*np.sin(x*6)+noise(x,7,39)*5
    growl = signal.sawtooth(np.cumsum(pitch)*2*np.pi/SR,.18) + rng.normal(0,.23,x.size)
    a = np.zeros_like(x)
    for f in [245, 525, 1212]:
        a += signal.lfilter(*signal.iirpeak(f, 4, SR),growl)
    a *= env(x,.069,.32)
    save('roar',a,.6)
    save('beast',a+.23*noise(x,94,720)*env(x,.029,.19),.32)
    save('death', noise(x,62,540)*env(x,.025,.22)+1.2*osc(49+273*np.exp(-5*x))*env(x,.009,.36),1.04)
    x = t(.43)
    save('shaft', thud(x, 172, .039) + .53*mode(x, 437, .036))
    a = thud(x, 97) + noise(x, 240, 1710)*env(x, .001, .092)
    shower(a, 54, .275, 'sparks', .9)
    save('embers', a, .23)
    a = thud(x, 137)
    shower(a, 36, .22, 'glass', 1.15)
    save('shatter', a, .32)
    save('burst', thud(x, 81)+osc(302*np.exp(-x*11))*env(x,.003,.091)+.4*air(x,.16,760,3320),.31)

def landscape(name, length):
    # Grava além do fim para sobrepor o início e fechar o ciclo sem salto.
    overlap = 3
    seconds = length + overlap
    x = t(seconds)
    a = np.zeros((x.size, 2))

    def gust(lo, hi, volume, rate=.35):
        # Movimento independente dos dois lados com centro compartilhado.
        shared = noise(x, lo, hi)
        for side in (0, 1):
            rand_db = np.interp(x, np.linspace(0, seconds, int(seconds*rate)+3),
                                rng.uniform(.22, 1, int(seconds*rate)+3))
            a[:, side] += volume*rand_db*(.72*shared+.63*noise(x,lo,hi))

    def scatter(number, source, volume, echo=0):
        for s in rng.uniform(0, seconds, number):
            sample = source()
            if echo:
                sample = room(sample, echo)
            put(a, s, sample, rand(.32, 1)*volume, rand(-.92,.92))

    def bird():
        y = t(rand(.09, .29))
        shape = np.linspace(0, 1, len(y))
        f = rand(1640,3480)*(1+rand(-.37,.34)*shape+.14*np.sin(5.1*shape)+.022*np.sin(180*y))
        return osc(f)*np.sin(np.pi*shape)**2

    def cricket():
        y = t(rand(.25,.61))
        return osc(rand(3900,5100)+44*np.sin(y*191))*np.sin(y*rand(73,94))**6*np.hanning(len(y))

    def drip():
        y = t(.41)
        return osc(rand(350,960)*(1+.83*(1-np.exp(-y/.022))))*env(y,.001,.024)+.35*noise(y,650,2700)*env(y,.003,.041)

    def creak():
        y = t(rand(.41,1.6))
        f = rand(105,370) + 29*np.sin(6*y)+noise(y,8,29)*7
        return (osc(f)+.41*osc(f*2.56))*(.8+.2*noise(y,20,70))*np.hanning(len(y))**2

    def howl():
        y = t(rand(3, 7))
        f = rand(186,427)*(1+.10*np.sin(y*1.17)+.08*np.sin(y*1.95))
        return (osc(f)+.75*noise(y,220,391))*np.hanning(len(y))**2

    def grit():
        y = t(.25)
        return noise(y,rand(150,1100), 4900)*env(y,.001,rand(.009,.04))

    def crack():
        y = t(.49)
        return thud(y,rand(161,250),.035)+.67*mode(y,rand(412,1210),.043)

    if name in ('forest','plains','village','roots'):
        gust(82,465,.67)
        gust(740,5300,.32 if name != 'roots' else .095,1.2)
        scatter(76,grit,.26)
        if name in ('forest','plains'):
            for s in rng.uniform(0, seconds, 9 if name == 'forest' else 4):
                pan = rand(-.93,.93)
                for i in range(rng.integers(2,5)):
                    put(a,s+i*.27,bird(),rand(.14,.58),pan)
            scatter(24 if name == 'plains' else 7,cricket,.22)
        if name == 'village':
            for s in rng.uniform(0, seconds, 3):
                for i in range(3):
                    put(a,s+i*.63,mode(t(.6),723,.11)+thud(t(.6),161),.92,-.52)
            scatter(8,creak,.58)
        if name == 'roots':
            scatter(15,drip,.84,.84)
            scatter(9,creak,.66,.95)
            scatter(16,cricket,.13)
    elif name in ('harbor','lighthouse'):
        gust(61,338,.95)
        gust(436,2796,.54)
        for s in np.arange(0,seconds,5.4):
            y = t(rand(4.5,7))
            wash = noise(y,217,3410)*np.hanning(len(y))**2
            put(a, s, wash,.65,rand(-.72,.72))
        scatter(10,creak,.72,.61)
        if name == 'harbor':
            scatter(6,bird,.61)
        else:
            scatter(7,howl,.34)
            scatter(15,drip,.86,1.2)
    elif name in ('snow','desert','glacier'):
        gust(62,360,.95)
        gust(490,2060,.31)
        gust(2370,7100,.17 if name == 'desert' else .076)
        scatter(6 if name == 'desert' else 12,howl,.34)
        if name == 'desert':
            scatter(97,grit,.25)
            scatter(7,cricket,.17)
        if name == 'glacier':
            scatter(13,crack,.71,1.11)
            scatter(8,creak,.47,1.3)
    elif name in ('crater','abyss'):
        gust(41,178,1.28)
        gust(238,1230,.53)
        gust(1400,5200,.138)
        scatter(350,grit,.67)
        scatter(43,lambda: thud(t(.29),rand(79,169)),.76)
        scatter(8,howl,.36)
        if name == 'abyss':
            scatter(17,creak,.46,1.38)
            scatter(5,lambda: noise(t(2),45,110)*env(t(2),.1,.52),1.66,.6)
    else:
        gust(52,236,1.07)
        gust(310,1170,.29)
        if name in ('mine','cave','crypt'):
            scatter(29 if name == 'cave' else 11,drip,1.26,1.34)
        if name in ('crypt','tomb'):
            scatter(8,howl,.36)
            scatter(7,creak,.43,1.63)
        if name in ('mine','fort'):
            scatter(10,crack,.53,1)
            scatter(7,creak,.75,.94)
            scatter(5,lambda: mode(t(.84),rand(270,520),.14),.55,1)
        if name in ('tomb','nest'):
            gust(1020,6200,.12,1.27)
            scatter(112,grit,.33)
        if name == 'nest':
            for s in rng.uniform(0,seconds,11):
                pan = rand(-.9,.9)
                for i in range(6):
                    put(a,s+.069*i,grit(),rand(.28,.62),pan)
    n = overlap*SR
    angle = np.linspace(0, np.pi/2, n)[:,None]
    a[:n] = a[:n]*np.sin(angle)+a[-n:]*np.cos(angle)
    a = a[:-n]
    a *= .108/np.sqrt(np.mean(a*a))
    with sf.SoundFile(OUT/'ambience'/(name+'.ogg'), 'w', SR, 2, subtype='VORBIS') as out:
        for start in range(0, len(a), 4096):
            out.write(.87*np.tanh(a[start:start+4096]))


if __name__ == '__main__':
    for folder in ['ambience','fx']:
        (OUT/folder).mkdir(parents=True,exist_ok=True)
    effects()
    for index, scene in enumerate(['forest','plains','desert','snow','crater','village','harbor',
                                   'crypt','cave','mine','roots','fort','lighthouse','tomb',
                                   'nest','glacier','abyss']):
        print(scene, flush=True)
        landscape(scene, 29+index%6)
