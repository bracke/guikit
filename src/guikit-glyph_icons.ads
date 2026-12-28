with Guikit.Draw;

--  The line glyphs of a toolbar: back, forward, up, a plus, a bin, a menu's
--  three bars, the three pictures of a view switcher, and the signs of what
--  is done to a document (open, new, reload, save, extract, verify, the side
--  panel, undo, whitespace) and to a preview (open it outside, full screen,
--  its own size). Each
--  is drawn in thin strokes on a 64-unit grid, in one colour.
--  files serves them to its toolbar; archive draws them with Draw.
--
--  A definition is text in Guikit.Draw's icon format (Icon_Format_Name).
--
--  Task safety: the functions are pure. Draw appends to the caller's vector.
package Guikit.Glyph_Icons is

   type Glyph_Kind is
     (Menu,
      Home,
      Back,
      Forward,
      Parent,
      Down,
      Create,
      Delete,
      View_Small,
      View_Large,
      View_Details,
      Open,
      New_Document,
      Reload,
      Save,
      Extract,
      Verify,
      Side_Panel,
      Open_Outside,
      Full_Screen,
      Full_Size,
      Print,
      Undo,
      Whitespace);

   --  The identifier of a glyph, as a definition names it ("toolbar-back").
   --
   --  @param Kind The glyph.
   --  @return Its identifier.
   function Id (Kind : Glyph_Kind) return String;

   --  The definition of the glyph named Icon_Id.
   --
   --  @param Icon_Id A glyph's identifier (see Id).
   --  @param Producer What stands before the format's name in the first line
   --    ("files-" gives "files-icon-v1"), or "" for the name alone.
   --  @return The definition, or "" when Icon_Id names none of these glyphs.
   function Definition
     (Icon_Id  : String;
      Producer : String := "")
      return String;

   --  Draw a glyph Size pixels square from (X, Y) in Color, at sub-pixel
   --  precision so thin strokes read smoothly. A glyph that would leave the
   --  clip is not drawn.
   --
   --  @param Triangles Receives the glyph.
   --  @param Clip_Width Width of the frame.
   --  @param Clip_Height Height of the frame.
   --  @param Kind The glyph.
   --  @param X Left edge.
   --  @param Y Top edge.
   --  @param Size Side of the square the glyph is drawn in.
   --  @param Color The colour of its strokes.
   procedure Draw
     (Triangles   : in out Guikit.Draw.Triangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Kind        : Glyph_Kind;
      X           : Natural;
      Y           : Natural;
      Size        : Natural;
      Color       : Guikit.Draw.Render_Color := Guikit.Draw.Text_Color);

end Guikit.Glyph_Icons;
