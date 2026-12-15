// FrontierOS — Wheeler, Rawson & Co. Context Menu Theme
// Palette: Ink Black #11100E | Charcoal Slate #1D1A17 | Aged Parchment #E6D9BE
//          Burnished Brass #C89F5D | Dead Eye Crimson #B81D24

theme
{
    name = "modern"
    dark = true

    background
    {
        color = #11100E
        opacity = 94
        effect = 2
    }

    border
    {
        enabled = true
        size = 1
        color = #C89F5D
        opacity = 45
        radius = 2
    }

    shadow
    {
        enabled = true
        size = 6
        opacity = 48
        color = #0A0908
    }

    separator
    {
        size = 1
        color = #C89F5D
        opacity = 25
    }

    item
    {
        opacity = 100
        prefix = 1

        text
        {
            normal = #E6D9BE
            select = #E6D9BE
            normal-disabled = #8E826C
            select-disabled = #8E826C
        }

        back
        {
            normal = default
            select = #1D1A17
            normal-disabled = default
            select-disabled = #181512
        }

        border
        {
            normal = default
            select = #C89F5D
            radius = 2
        }

        padding
        {
            left = 10
            right = 12
            top = 5
            bottom = 5
        }
    }

    font
    {
        size = 13.5
        name = "Crimson Pro"
        weight = 500
    }

    symbol
    {
        normal = #C89F5D
        select = #E6D9BE
        normal-disabled = #6E6454
        select-disabled = #6E6454
    }

    image
    {
        enabled = true
        scale = 0.92
    }
}
