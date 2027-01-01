with Interfaces;

package Guikit.Vulkan.Software is

   --  A frame painted on the CPU, as Present_Frame draws it on the GPU: for a
   --  page printed where no renderer without a window can be made (MoltenVK
   --  ends the process on some Intel Macs), and to check the GPU's pictures.
   --
   --  The batch's triangles are filled in order, each pixel whose centre lies
   --  inside (shared edges by the top-left rule, as Vulkan does), coloured as
   --  guikit's fragment shader colours it: a palette colour, a glyph's
   --  coverage from the text atlas tinting it, or a picture's own colour from
   --  the icon atlas or the dynamic image, sampled at the nearest texel.
   --  They are blended over the frame in linear light, as an sRGB target
   --  blends, onto the colour Present_Frame clears to.

   --  Four bytes a pixel, red, green, blue, alpha (always 255), top row
   --  first, in sRGB.
   type Pixel_Buffer is array (Natural range <>) of Interfaces.Unsigned_8;

   --  Paint Batch, as Build_Submission made it for a Width by Height frame.
   --
   --  @param Batch The frame's triangles and textures.
   --  @param Width The frame's width in pixels.
   --  @param Height The frame's height in pixels.
   --  @param Pixels Receives the frame.
   procedure Paint
     (Batch  : Submission_Batch;
      Width  : Positive;
      Height : Positive;
      Pixels : out Pixel_Buffer)
     with Pre => Pixels'Length = Width * Height * 4;

end Guikit.Vulkan.Software;
