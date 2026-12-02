extends RefCounted
# Original procedural mechanical effects. No music or network resources.
static func make_player(parent: Node,kind: String,looped: bool=false) -> AudioStreamPlayer:
    var rate=22050
    var count=rate if looped else int(rate*.18)
    var bytes=PackedByteArray()
    bytes.resize(count*2)
    var rng=RandomNumberGenerator.new()
    rng.seed=51731 if kind=="ratchet" else 83171
    var filtered=0.0
    for i in range(count):
        var t=float(i)/float(rate)
        var raw=rng.randf_range(-1.0,1.0)
        filtered=lerpf(filtered,raw,.17)
        var envelope=1.0
        var sample=0.0
        if kind=="ratchet":
            envelope=exp(-t*25.0)
            sample=(raw*.44+sin(TAU*240*t)*.20+sin(TAU*890*t)*.16)*envelope
        elif kind=="fit":
            envelope=exp(-t*19.0)
            sample=(filtered*.48+sin(TAU*115*t)*.38)*envelope
        elif kind=="scrub":
            sample=(raw-filtered)*.20*(.72+.20*sin(TAU*7*t))
        else:
            sample=(raw*.24+filtered*.48)*(.85+.12*sin(TAU*13*t))
        var edge=minf(1.0,minf(float(i),float(count-1-i))/90.0)
        bytes.encode_s16(i*2,roundi(clampf(sample*edge,-.95,.95)*32767.0))
    var stream=AudioStreamWAV.new()
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate=rate
    stream.data=bytes
    if looped:
        stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
        stream.loop_begin=0
        stream.loop_end=count
    var player=AudioStreamPlayer.new()
    player.stream=stream
    player.volume_db=-12.0
    parent.add_child(player)
    return player
