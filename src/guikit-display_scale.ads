--  The scale a window draws at, from what the window system reports: the
--  framebuffer's size against the window's (a Retina display, a scaled
--  Wayland output) and the window's content scale (a Windows or X11 display
--  at 150%). Every application that draws text at the display's resolution
--  asks the same questions; the answers are here, pure, for any of them.
package Guikit.Display_Scale is

   --  Framebuffer pixels per window pixel, from 1 to 8.
   --
   --  @param Frame_Width The framebuffer's width.
   --  @param Window_Width The window's width.
   --  @param Current The ratio in use, kept while either width is unknown (0).
   --  @return The ratio to draw at.
   function Pixel_Ratio (Frame_Width, Window_Width : Natural; Current : Float) return Float is
     (if Window_Width > 0 and then Frame_Width > 0
      then Float'Min (8.0, Float'Max (1.0, Float (Frame_Width) / Float (Window_Width)))
      else Current);

   --  The scale to draw at, from both of the window system's answers. Where
   --  the framebuffer is larger than the window that ratio already is the
   --  display's scale, and the content scale, which says the same, is not
   --  applied again. Where the two are the same size (Windows, X11) the
   --  desktop's scale reaches the window only as its content scale.
   --
   --  @param Frame_Width The framebuffer's width.
   --  @param Window_Width The window's width.
   --  @param Content_Scale The window's content scale (1.0 for none).
   --  @param Current The scale in use, kept while either width is unknown (0).
   --  @return The scale to draw at, from 1 to 8.
   function Display_Scale
     (Frame_Width, Window_Width : Natural;
      Content_Scale             : Float;
      Current                   : Float) return Float is
     (if Window_Width = 0 or else Frame_Width = 0 then Current
      elsif Frame_Width > Window_Width then Pixel_Ratio (Frame_Width, Window_Width, Current)
      else Float'Min (8.0, Float'Max (1.0, Content_Scale)));

   --  A size in window pixels (a font size, a line height) in framebuffer
   --  pixels.
   --
   --  @param Size The size, in window pixels.
   --  @param Ratio The scale drawn at (Display_Scale).
   --  @return The size in framebuffer pixels, at least 1.
   function Scaled (Size : Positive; Ratio : Float) return Positive is
     (Positive'Max (1, Natural (Float (Size) * Ratio)));

end Guikit.Display_Scale;
