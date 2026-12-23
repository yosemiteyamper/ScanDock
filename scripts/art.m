// Original resolution-independent ScanDock glyphs, controls and launcher.
#import <Cocoa/Cocoa.h>

static NSColor *rgb(int c) {
    return [NSColor colorWithRed:(c>>16)/255.0 green:((c>>8)&255)/255.0 blue:(c&255)/255.0 alpha:1];
}
static void fill(int c, NSRect r) { [rgb(c) setFill]; NSRectFill(r); }
static void gradient(NSRect r,int a,int b) {
    [[[NSGradient alloc] initWithStartingColor:rgb(a) endingColor:rgb(b)] drawInRect:r angle:90];
}
static void bars(float x,float y,float w,float h,int color) {
    int widths[] = {2,1,1,2,3,1,1,1,2,2,1,1,3,2,1,2,2,1,1,1,2};
    for(int i=0;i<21;i++) {
        float step=widths[i]*w/33;
        if(!(i%2)) fill(color,NSMakeRect(x,y,step,h));
        x+=step;
    }
}
static void icon(float side) {
    [NSGraphicsContext saveGraphicsState];
    NSAffineTransform *t=[NSAffineTransform transform];
    [t scaleBy:side/114]; [t concat];
    NSRect rect=NSMakeRect(0,0,114,114);
    gradient(rect,0x59748b,0x0b1620);
    for(int i=0;i<114;i+=3) {
        [[NSColor colorWithWhite:1 alpha:.035] set]; NSRectFillUsingOperation(NSMakeRect(0,i,114,1),NSCompositingOperationSourceOver);
    }
    gradient(NSMakeRect(10,18,94,77),0x07121b,0x95acbb);
    gradient(NSMakeRect(12,20,90,73),0xf7fbf9,0xc0ced2);
    bars(19,28,76,55,0x132331);
    for(int i=8;i>=1;i--){
        [[NSColor colorWithRed:1 green:.05 blue:.03 alpha:.11]set];
        NSRectFillUsingOperation(NSMakeRect(5,56-i,104,2*i),NSCompositingOperationSourceOver);
    }
    fill(0xff3527,NSMakeRect(4,54,106,4));
    fill(0xffede6,NSMakeRect(7,55.5,100,1));
    [[NSColor colorWithWhite:1 alpha:.14]set];
    NSBezierPath *gloss=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(-35,-62,184,110)];
    [gloss fill];
    [NSGraphicsContext restoreGraphicsState];
}
static void png(NSString *name,int w,int h,void (^draw)(void)) {
    for(int s=1;s<=2;s++) {
        NSBitmapImageRep *im=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
            pixelsWide:w*s pixelsHigh:h*s bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES
            isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        [NSGraphicsContext saveGraphicsState];
        [NSGraphicsContext setCurrentContext:[NSGraphicsContext graphicsContextWithBitmapImageRep:im]];
        NSAffineTransform *t=[NSAffineTransform transform];
        [t translateXBy:0 yBy:h*s]; [t scaleXBy:s yBy:-s]; [t concat];
        draw();
        [NSGraphicsContext restoreGraphicsState];
        NSString *file=[NSString stringWithFormat:@"assets/%@%@.png",name,s==1?@"":@"@2x"];
        [[im representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:file atomically:YES];
    }
}
int main(void) {
    @autoreleasepool {
        png(@"Icon",57,57,^{icon(57);});
        png(@"Default",320,480,^{
            gradient(NSMakeRect(0,0,320,480),0x263e50,0x101b23);
            [NSGraphicsContext saveGraphicsState];
            NSAffineTransform *t=[NSAffineTransform transform]; [t translateXBy:117 yBy:163]; [t concat];
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(0,0,86,86) xRadius:15 yRadius:15] addClip];
            icon(86); [NSGraphicsContext restoreGraphicsState];
        });
        png(@"trigger",296,54,^{
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(0,0,296,54) xRadius:10 yRadius:10] addClip];
            gradient(NSMakeRect(0,0,296,54),0xb5e0ff,0x102c4a);
            gradient(NSMakeRect(1,1,294,52),0x3886c7,0x095092);
            gradient(NSMakeRect(1,1,294,25),0x8dbde6,0x438ac6);
        });
        png(@"finder",320,228,^{
            for(int x=0;x<2;x++) for(int y=0;y<2;y++) {
                fill(0xb9ffd2,NSMakeRect(x?283:12,y?196:30,25,3));
                fill(0xb9ffd2,NSMakeRect(x?305:12,y?174:30,3,25));
            }
            fill(0xff4332,NSMakeRect(16,114,288,1));
        });
        for(int i=0;i<5;i++) png([NSString stringWithFormat:@"tab%d",i],28,28,^{
            [[NSColor whiteColor] set];
            if(i==0) bars(1,5,26,18,0xffffff);
            if(i==1) for(int j=0;j<4;j++) fill(0xffffff,NSMakeRect(2+j*6,20-5*j,4,5+j*5));
            if(i==2 || i==4) {
                NSBezierPath *p=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(3,3,22,22)];
                p.lineWidth=2.7; [p stroke];
                fill(0xffffff,NSMakeRect(12.5,i==2?6:12,3,i==2?9:9));
                fill(0xffffff,i==2?NSMakeRect(13,13,7,3):NSMakeRect(12.5,7,3,3));
            }
            if(i==3) for(int j=0;j<3;j++) {
                fill(0xffffff,NSMakeRect(4,5+j*8,20,2));
                fill(0xffffff,NSMakeRect(j==1?16:7,3+j*8,5,6));
            }
        });
    }
}
