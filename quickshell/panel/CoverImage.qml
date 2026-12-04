import QtQuick

// A cover that keeps showing the previous picture while the next one loads, instead of going
// blank for that moment: a new track's cover (TIDAL's are 1280px JPEGs fetched over https) took a
// few hundred ms, and the disc showed nothing meanwhile. `want` is loaded by a hidden Image; once
// it is ready this one switches to it, a cache hit (same url and size), so there is no empty frame.
// A cover that fails to load or an empty `want` is shown as it is (nothing). Give it
// Sys.coverSize as sourceSize: Sys loads the next track's cover at that size before it changes
// the title, so this one finds it in the cache and the two change together.
Image {
    id: root

    property url want

    asynchronous: true

    // Set by hand, not bound: right after `source` is set the load has run, so a cover already in
    // the cache is Ready there and then (no status change follows) and is shown in the same
    // moment as the title that came with it, not a frame later.
    onWantChanged: {
        next.source = want;
        next.take();
    }

    Image {
        id: next
        visible: false
        asynchronous: root.asynchronous
        smooth: root.smooth
        fillMode: root.fillMode
        sourceSize: root.sourceSize
        function take() {
            if (status !== Image.Loading)
                root.source = source;
        }
        onStatusChanged: take()
        Component.onCompleted: {
            source = root.want;
            take();
        }
    }
}
