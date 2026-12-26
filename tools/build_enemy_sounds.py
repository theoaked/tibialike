"""Gera os efeitos vocais e corporais dos inimigos com NumPy, SciPy e SoundFile.
Execute python tools/build_enemy_sounds.py e importe os WAVs no Godot.
"""
import numpy as np
from scipy import signal
from build_audio import OUT, SR, env, mode, noise, osc, put, rand, save, t, thud

TAU = 2*np.pi


def envelope(x, times, values):
    return np.interp(x/x[-1], times, values)


def voice(dur, pitch, resonances, breath=.22, rough=.17):
    """Glote irregular e ruído de ar passam por ressonâncias do trato vocal."""
    x = t(dur)
    freq = envelope(x, np.linspace(0, 1, len(pitch)), pitch)
    freq *= 1 + noise(x, 8, 69)*rough*.55
    phase = (TAU/SR) * np.cumsum(freq)
    pulse = signal.sawtooth(phase, width=.08) + rough * np.sin(.49*phase)
    pulse *= 1 + noise(x, 28, 117)*rough + rough*np.sin(phase*.519)
    amp = envelope(x, [0, .05, .22, .62, .88, 1], [0, .87, 1, .74, .35, 0])
    source = pulse + breath*noise(x, 117, 6400)
    a = .105*pulse
    for i, hz in enumerate(resonances):
        a += signal.lfilter(*signal.iirpeak(hz, 4.4, SR), source) / (1+.55*i)
    return amp * np.tanh(a*2.5)


def squeak(bat, death):
    # Guinchos breves, queda de frequência dos morcegos e bater de asas.
    out = t(.48)*0
    for i, start in enumerate([0, .083, .175] if bat else [0, .136]):
        x = t(.055 if bat else .107)
        hz = [5300, 3790, 3000] if bat else [1970, 3270, 2350]
        if death:
            hz = [z*(.84-.17*i) for z in hz]
        f = envelope(x, [0, .48, 1], hz)*(1 + .025*noise(x,9,76))
        a = osc(f) + .22*osc(2*f) + .13*noise(x,900,6300)
        put(out, start, a*np.hanning(len(x))**.65, .77-.13*i)
        if bat:
            x = t(.171)
            put(out, start+.01, noise(x,180,1400)*np.hanning(len(x)), .35)
    return out[:int((.38 if bat else .28)*SR)]


def rattle(stone, death):
    # Choques secos com pequenos repiques de intensidade decrescente.
    out = t(.67 if death else .42)*0
    x = t(.17)
    times = [0, .036, .083, .12, .204, .296, .36, .465] if death else [0, .031, .11, .15, .198]
    for i, start in enumerate(times):
        hz = rand(128, 242) if stone else rand(535, 1150)
        a = mode(x, hz, .018, (1, 1.62, 2.84, 3.39), .00014)
        a += noise(x, 85 if stone else 1800, 950 if stone else 6800)*env(x, .00025, .009)*.66
        if stone:
            a += thud(x, hz*.42)*1.35
        put(out, start, a, rand(.6, 1.2)*(1-.055*i))
    out += noise(out, 147, 2470)*np.hanning(len(out))*(.24 if stone else .054)
    return out


def hiss(scorpion, death):
    x = t(.46 if death else .34)
    whisper = noise(x, 1010, 5980) + noise(x, 4100, 4700)
    a = whisper*env(x, .034, .13)*(.41 if scorpion else .84)
    y = t(.057)
    for i in range(5 if scorpion else 8):
        freq = rand(297, 630) if scorpion else rand(1204, 2780)
        if death:
            freq *= .93**i
        click = mode(y, freq, .009) + noise(y, 700, 5900)*env(y, .00012, .005)
        put(a, i*(.060 if scorpion else .026), click, 1 if scorpion else .58)
    return a


def slime(death):
    x = t(.56 if death else .41)
    a = noise(x,117,1120)*env(x,.012,.063)
    for s in np.sort(rand(0, x[-1]-.091, 24)):
        y = t(.105)
        f = rand(105, 740)*(1 + .92*(1-np.exp(-y/.029)))
        put(a, s, osc(f)*env(y,.001,.021), rand(.29, 1.19)*(1-.47*s))
    return a


def wood(death):
    x = t(.69 if death else .53)
    f = envelope(x, [0, .46, 1], [189, 315, 76] if death else [117, 263, 178])
    a = (osc(f)+.46*osc(f*2.76))*np.hanning(len(x))*(1+.51*noise(x,14,35))
    y = t(.11)
    for start in rand(0, x[-1]-.105, 24):
        snap = mode(y,rand(140,700),.013)+noise(y,1200,4900)*env(y,.00022,.008)
        put(a, start, snap, rand(.31, 1.1))
    return a


def emit(name, alert, death, echo=.12):
    save('enemy/'+name, alert, echo)
    save('enemy/'+name+'_down', death, echo)


def main():
    (OUT/'fx'/'enemy').mkdir(parents=True, exist_ok=True)
    emit('rat', squeak(False, False), squeak(False, True))
    emit('bat', squeak(True, False), squeak(True, True))
    emit('bones', rattle(False, False), rattle(False, True), .19)
    emit('rock', rattle(True, False), rattle(True, True), .28)
    emit('spider', hiss(False, False), hiss(False, True))
    emit('scorpion', hiss(True, False), hiss(True, True))
    emit('slime', slime(False), slime(True))
    emit('tree', wood(False), wood(True), .24)
    # Emissão, duração, curva de alerta, curva final, formantes, ar e aspereza.
    for name, dur, alert, death, formants, air, rasp in [
        ('wolf', .45, [89,109,175,389,259,127,88], [416,640,430,213,142], [594,1196,2661], .19,.21),
        ('boar', .39, [98,165,124,107,84], [160,446,390,155,136], [385,805,1990], .37,.33),
        ('goblin', .32, [161,318,249,125], [284,337,165,98], [798,1871,2671], .33,.19),
        ('raider', .33, [127,182,137,96], [126,140,82,53], [615,1210,2517], .35,.11),
        ('orc', .46, [87,127,104,57], [119,90,57,46], [456,802,1670], .39,.33),
        ('giant', .68, [52,82,105,71,46], [113,72,55,45,36], [260,518,1142], .29,.32),
        ('dragon', .87, [66,93,173,136,58], [175,96,72,36], [320,705,1730], .52,.29),
        ('mummy', .59, [93,122,146,124], [162,117,98,81], [312,740,1350], .65,.16),
        ('wraith', .77, [167,289,342,265], [364,297,220,122], [590,1810,2780], .73,.067),
        ('void', .82, [49,69,112,74], [121,87,54,37], [237,602,1192], .58,.38),
    ]:
        a = voice(dur, alert, formants, air, rasp)
        b = voice(dur*1.24, death, formants, air, rasp*.86)
        if name == 'boar':
            a *= .58+.42*np.cos(TAU*5*t(dur))
        if name == 'wolf':
            a *= envelope(t(dur),[0,.32,.45,.51,.9,1],[.6,.79,.2,1,.83,0])
        if name in ('wraith', 'void'):
            sub = 44 if name == 'wraith' else 23
            for clip in (a,b):
                clip *= (.62+.38*np.sin(TAU*sub*np.arange(len(clip))/SR))
        emit(name, a, b, .62 if name in ('wraith','void') else .19)
    # Uivo de encontro separado da mordida curta de combate.
    howl = voice(1.19, [221, 342, 437, 469, 463, 455, 452, 441, 408, 336, 247],
                 [478, 952, 2260], .068, .026)
    x = t(1.19)
    howl *= envelope(x, [0, .21, .46, .75, 1], [.02, .79, 1, .48, 0])
    save('enemy/howl', howl, .64)


if __name__ == '__main__':
    main()
