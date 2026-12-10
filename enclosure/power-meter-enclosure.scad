/*
	Power meter enclosure
	copyright 2026 by steve walker
	released under the GNU GPL v3

	Hinged, magnet-closing project box for the Wi-Fi power meter.
	This configuration has:
	  - a 1.3" 128x64 OLED window in the lid
	  - an XT60 male port on each end of the base (power in / power out)
	  - a USB slot in the right side of the lid for the microcontroller

	built with HDHingeBox (https://github.com/swalker2600/HDHingeBox)

	Needs HDHingeBox in the OpenSCAD library folder, e.g.
	ln -s ~/github/HDHingeBox ~/.local/share/OpenSCAD/libraries/HDHingeBox
*/

// helper variables used by other settings go above the include
span = 70;

include <HDHingeBox/HDHingeBox.scad>   // must come before the settings

$fa = 1;
$fs = ($preview) ? 1 : 0.1;
$fn = 30;

// box settings (anything not set here uses the library default)
inplace           = false;   // true = show assembled, false = laid out for printing
showtop           = true;
showBase          = true;
showBasePlate     = false;
showButtons       = true;   // include the print-in-place button caps
hinges            = true;
magHoles          = true;   // magnet closers (false = screw-down lid)
screwHoles        = false;
supports          = false;   // full height corner supports
taperedSupports   = true;   // tapered corner supports (less material)
lipHeight         = 0;   // rain tight lip/seal around top edges
rims              = true;   // stiffening rim around the open end of each half
basePlate         = false;   // put all base/bottom addons onto a 1mm drop-in plate
angle             = 0;   // lid slope in degrees
width             = 90;
depth             = 45;
topHeight         = 15;
baseHeight        = 27;
iradius           = 4.2;   // inside corner radius (>= supportRadius, 4.2 for 6mm magnets)
chamfer           = 0.5;   // outside edge chamfer
ichamfer          = 0.5;   // inside edge chamfer
ws                = 1.2;   // wall size
topThickness      = 2;
bottomThickness   = 1.2;
numHinges         = 2;
hingeBore         = 3;
hingeDia          = hingeBore*2.5;
hingeWidth        = 25/3;   // screw length / 3  (M3x25 screw)
magDia            = 6;   // set to the magnets you plan on using
supportWS         = 1.2;
supportShift      = 0;
supportCollar     = 8;   // how far the tapered support collar comes down
testPart          = false;
buttonAngle       = 25;   // smaller angle = less gap, harder to print in place
buttonSize        = 15;   // diameter at the large end
buttonSides       = 4;   // 4 = square, 30 = roundish
buttonSwitchWidth = 7;   // 6x6 micro switches + wiggle room
buttonSwitchHeight= 7;   // fits 6x6x5 micro switches
buttonOffset      = 3.0;   // how far the button sticks up
buttonEFoot       = 0.2;   // enlarge frame hole for elephant foot

cutouts = [

	/* more examples:
	[enable,"top", sTop, -width/2+20,0,0,"display-oled128x64-1.3in-encoder"],
	[enable,"base",sBack,0,-baseHeight/2+bottomThickness+2+5.3,0,"usbc",[true]],
	[enable,"base",sBack,0,2,90,"powerbutton"],
	[enable,"base",sFront,10,-5,0,"usbc"],
	[enable,"top", sTop,0,-20,0,"cylinder",[40,4]],
	[enable,"top", sTop,0,30,0,"display-oled128x64-2.42in"],
	[enable,"top", sTop,span/2,-15,0,"button",[2,2,1,1,6]],
	[enable,"top", sTop,span/2-24,-8,0,"write",["3.3V",5,true]],
	*/

	// 1.3" oled
	[enable, "top",sTop,-width/2+26,0,0,"display-oled128x64-1.3in"],

	// 128x32 display
	[disable,"top",sTop,-20,9,0,"cube",[32,12,99]],

	// buttons / encoder
	[disable,"top",sTop,-20,-depth/2+12,0,"holes",[12,18]],
	[disable,"top",sTop,0,0,0,"display-oled128x64-1.3in-encoder"],
	[disable,"top",sTop,0,-10,0,"cylinder",[7,99]],
	[disable,"top",sTop,0,-10,0,"holes",[7,45]],

	// power
	[disable,"base",sBack, -30,0,0,"xt60-female"],
	[enable, "base",sLeft,   0,0,0,"xt60-male"],
	[enable, "base",sRight,  0,0,0,"xt60-male"],
	[disable,"base",sLeft,  0,ws,0,"cube",[2,baseHeight,10]],

	// usb to mcu
	[enable,"top",sRight,0,-1,0,"cube",[12,7,21]],

	// 80mm fan hole + mounts
	[disable,"top",sTop,0,0,0,"holes",[4.5,fanHoleSpacing(80),fanHoleSpacing(80)]],
	[disable,"top",sTop,0,0,0,"cylinder",[75,4]],

	// row of xt60 ports on the back
	for(x=[0])
		[disable,"base",sBack,x,0,0,"xt60-male"],

	// labels for xt60 ports
	for(x=[-2:2])
		[disable,"base",sBack,width/5*x,-11,0,"write",[
			(x == 0) ? "PWR" : (x < 0) ? str(x+3) : str(x+2), 5, true]],

	// back wire slots
	for(x=[1,2])
		[disable,"base",sBack,width/6*x,-4,90,"usbc"],

	// front vents
	for(x=[-width/2+10:10:width/2-10])
		[disable,"base",sFront,x,-8,90,"usbc"],

	// side vents
	for(x=[-depth/2+10:10:depth/2-10])
		[disable,"base",sLeft,-x,-8,90,"usbc"],
	for(x=[-depth/2+10:10:depth/2-10])
		[disable,"base",sRight,-x,-8,90,"usbc"],
];

addons = [

	[disable,"base",sBottom,0,depth/2-1,0,"standoffs",[4,2.8,15.8]],   // usb-c female red board
	[disable,"base",sBottom,-width/2+32,-depth/2+20,0,"pushcage",["relay-h/low"]],
	[disable,"base",sBottom, width/2-32,-depth/2+20,0,"pushcage",["relay-h/low"]],

	// extra stiffening rims can go anywhere
	[disable,"base",sBottom,0,0,0,"rim",[2,baseHeight]],
	[disable,"top", sBottom,0,0,0,"rim",[2,topHeight]],

	// button pref-board standoffs
	[disable,"top",sTop,-span/2,-15,0,"standoffs",[2,2.8,44.5,32]],
	[disable,"top",sTop, span/2,-15,0,"standoffs",[2,2.8,44.5,32]],

	[disable,"base",sBottom,0,-20,90,"pushcage",["esp32-s3"]],
	[disable,"base",sBottom,0,depth/2-30,0,"pushcage",["mini560-3.3"]],

	// cages for switch modules
	for(x=[-1.5:1.5])
		[disable,"base",sBottom,x*35,-20,90,"pushcage",["greenswitch"]],
];

hdbox();
