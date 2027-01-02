sub init()
    m.art = m.top.findNode("art")
    m.intro = m.top.findNode("intro")
    m.top.findNode("name").font.size = 110

    colors = Theme().events
    for i = 0 to colors.count() - 1
        bar = m.art.createChild("Poster")
        bar.id = "bar" + i.toStr()
        bar.uri = "pkg:/images/bar.9.png"
        bar.width = 120
        bar.height = 12
        bar.blendColor = colors[i]
        bar.opacity = 0
        x = 612 + i * 144
        bar.translation = [x - 400, 624]
        ' Each bar starts a moment after the one before it.
        animate(bar.id, i * 0.07, 0.4, [x - 400, 624], [x, 624])
    end for
    animate("name", 0.5, 0.4, [0, 464], [0, 440])
    fade("art", 1.5, 0.2, 1, 0)

    timer = m.top.findNode("handoverTimer")
    timer.observeField("fire", "onHandover")
    timer.control = "start"
    m.intro.control = "start"
end sub

' Slides a node into place while fading it in.
sub animate(id as string, delay as float, duration as float, fromPoint as object, toPoint as object)
    move = newAnimation(delay, duration).createChild("Vector2DFieldInterpolator")
    move.key = [0, 1]
    move.keyValue = [fromPoint, toPoint]
    move.fieldToInterp = id + ".translation"
    fade(id, delay, duration, 0, 1)
end sub

sub fade(id as string, delay as float, duration as float, fromOpacity as float, toOpacity as float)
    change = newAnimation(delay, duration).createChild("FloatFieldInterpolator")
    change.key = [0, 1]
    change.keyValue = [fromOpacity, toOpacity]
    change.fieldToInterp = id + ".opacity"
end sub

function newAnimation(delay as float, duration as float) as object
    animation = m.intro.createChild("Animation")
    animation.delay = delay
    animation.duration = duration
    animation.easeFunction = "outCubic"
    return animation
end function

sub onHandover()
    m.top.handover = true
end sub
