# Layout.jl - Full-viewport tactical game shell for play.snapshot.show

function Layout(children...)
    Div(
        :id => "snap-app-root",
        :class => "snap-viewport",
        children...,
    )
end
