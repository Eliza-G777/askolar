"""Browser tests only talk to the local site. Outside websites (GeoGebra, PhET, fonts, CDNs) are blocked,
so a test gives the same result on a laptop without internet and on GitHub Actions with it.
Use: await local_only(page_or_context, B)"""
async def local_only(target, base):
    async def handle(route):
        if route.request.url.startswith(base) or route.request.url.startswith('data:') or route.request.url.startswith('blob:'): await route.continue_()
        else: await route.abort()
    await target.route('**/*', handle)
