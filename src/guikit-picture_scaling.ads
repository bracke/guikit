with Guikit.Shared_Bytes;

package Guikit.Picture_Scaling is
   --  Resizing small pictures (thumbnails) without dropping or doubling their
   --  pixels: what is made smaller is averaged, what is made larger is blended
   --  between its neighbours.

   --  A picture at another size. Colours count by their opacity, so what is
   --  hidden under transparent pixels does not bleed into the visible ones.
   --
   --  @param Source The picture's RGBA bytes, row by row.
   --  @param Width Its width in pixels.
   --  @param Height Its height in pixels.
   --  @param To_Width The width wanted.
   --  @param To_Height The height wanted.
   --  @return The RGBA bytes of the resized picture; Source itself when it
   --    has that size already.
   function Scaled
     (Source    : Guikit.Shared_Bytes.Bytes;
      Width     : Positive;
      Height    : Positive;
      To_Width  : Positive;
      To_Height : Positive)
      return Guikit.Shared_Bytes.Bytes
     with Pre =>
       Long_Long_Integer (Guikit.Shared_Bytes.Length (Source))
         = Long_Long_Integer (Width) * Long_Long_Integer (Height) * 4
       and then Long_Long_Integer (To_Width) * Long_Long_Integer (To_Height) * 4
         <= Long_Long_Integer (Natural'Last);

end Guikit.Picture_Scaling;
