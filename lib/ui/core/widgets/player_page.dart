import 'dart:convert';

import '../../../domain/models/models.dart';
import '../../../domain/use_cases/post_link.dart';

/// What the hidden web view opens to play [link]: the address of a post, or a
/// page made here around the player.
///
/// Every page tells how the video goes through its title, "krietas:" and JSON,
/// and listens to `krietas.toggle()` and `krietas.seek(part)`. A title is
/// short, so the photos of a post wait in `krietas.photos`. The controls are
/// drawn by the app, so they are the same on every phone.
String playerPage(String link) {
  final post = PostLink.of(link);
  final address = const HtmlEscape().convert('${post?.player ?? link}');
  return switch (post?.platform) {
    null => _page(
      '<video src="$address" autoplay playsinline></video>'
      '<script>$videoScript</script>',
    ),
    // Their players for other pages show names and buttons, and refuse posts
    // with licensed music. The post's own page plays them all.
    Platform.instagram || Platform.tiktok => '${post!.player}',
    Platform.youtube => _page(
      '<iframe id="p" allow="autoplay; encrypted-media" '
      // YouTube refuses to play when it can't see which site asks.
      'referrerpolicy="strict-origin-when-cross-origin"></iframe>'
      '<script>$_say$_youtube'
      // Only a tall video has this picture.
      's.src="${post!.cover.replaceFirst('hqdefault', 'oardefault')}";'
      'f.src=${jsonEncode('${post.player}')}</script>',
    ),
  };
}

String _page(String body) =>
    '<!doctype html><html><head>'
    '<meta name="viewport" content="width=device-width,initial-scale=1">'
    '<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}'
    'iframe{position:absolute;border:0}</style>'
    '</head><body>$body</body></html>';

const _say = r'''
var said={},K=window.krietas={};
function say(o){for(var k in o)said[k]=o[k];document.title='krietas:'+JSON.stringify(said)}
''';

/// Finds the video of the page, on whichever page it runs, and lets it fill
/// the screen. A post without one tells which photos it has.
const videoScript =
    r'''
(function(){if(window.krietas)return;'''
    '$_say'
    r'''
var n=0,t=setInterval(function(){n++;
var v=document.querySelector('video');
if(v&&v.videoWidth){clearInterval(t);play(v);return}
if(v&&n<40)return;
var i=photos();
if(n>6&&i.length){clearInterval(t);K.photos=i;say({photos:i.length})}
},250);
function photos(){var o=[];
function add(u){if(u&&o.indexOf(u)<0)o.push(u)}
// Instagram writes all photos of a post into its page, but shows two.
[].forEach.call(document.scripts,function(s){
var x=s.textContent,at=x.indexOf('"carousel_media":[');if(at<0)return;
var m,r=/"image_versions2":\{"candidates":\[\{[^}]*?"url":("[^"]+")/g;r.lastIndex=at;
while(m=r.exec(x))add(JSON.parse(m[1]))});
if(!o.length)[].forEach.call(document.images,function(i){
if(i.naturalWidth>400&&/photomode|cdninstagram|fbcdn/.test(i.currentSrc||i.src))add(i.currentSrc||i.src)});
return o}
function play(v){
var b=document.createElement('div');
b.style.cssText='position:fixed;inset:0;z-index:2147483647;background:#000';
document.body.appendChild(b);b.appendChild(v);
// The rest of the page would only take strength from the video.
[].forEach.call(document.body.children,function(e){if(e!=b)e.style.setProperty('display','none','important')});
v.style.cssText='position:absolute;inset:0;width:100%;height:100%;object-fit:'+(v.videoHeight/v.videoWidth>1.6?'cover':'contain');
v.controls=false;v.loop=true;v.muted=false;
var held=false;
K.toggle=function(){held=!v.paused;held?v.pause():v.play()};
K.seek=function(p){v.currentTime=p*v.duration};
function start(){v.play().catch(function(){v.muted=true;v.play()})}
start();
setInterval(function(){if(v.paused&&!held)start();
say({now:v.currentTime,length:v.duration||0,playing:!v.paused})},250)}
})();
''';

/// The player stands a little outside the screen, where its names and buttons
/// are. A tall video fills the screen from edge to edge.
const _frame = r'''
var f=document.getElementById('p'),tall=true;
function fit(){var W=innerWidth,H=innerHeight,w=tall?Math.max(W,H*9/16):W;
f.style.width=w+'px';f.style.height=H+180+'px';f.style.left=(W-w)/2+'px';f.style.top='-90px'}
addEventListener('resize',fit);
function data(e){try{return typeof e.data=='string'?JSON.parse(e.data):e.data||{}}catch(x){return{}}}
''';

const _youtube =
    '$_frame'
    r'''
tall=false;fit();
var up=false;
function ask(func,args){f.contentWindow.postMessage(JSON.stringify({event:'command',func:func,args:args||[]}),'*')}
K.toggle=function(){ask(said.playing?'pauseVideo':'playVideo')};
K.seek=function(p){ask('seekTo',[p*(said.length||0),true])};
f.onload=function(){var t=setInterval(function(){if(up)clearInterval(t);
f.contentWindow.postMessage(JSON.stringify({event:'listening',id:1,channel:'widget'}),'*')},250)};
addEventListener('message',function(e){if(e.origin!='https://www.youtube-nocookie.com')return;
var d=data(e),i=d.info||{},o={};up=true;
if(d.event=='onError')o.failed=true;
if(typeof i.playerState=='number'){o.playing=i.playerState==1||i.playerState==3;if(i.playerState==0)ask('playVideo')}
if(typeof i.currentTime=='number')o.now=i.currentTime;
if(i.duration)o.length=i.duration;
for(var k in o){say(o);break}});
var s=new Image();s.onload=function(){tall=s.naturalHeight>s.naturalWidth;fit()};
''';
