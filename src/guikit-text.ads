with Ada.Containers.Indefinite_Vectors;

with Textrender;

with Guikit.Draw;

private with Ada.Finalization;
private with Guikit.Complex_Text;
private with Guikit.Rare_Scripts;

package Guikit.Text is
   --  Text rendering for guikit apps: load a monospace primary font plus a fallback
   --  chain into a shared glyph atlas, then rasterize a frame's text commands into
   --  positioned glyph quads the Vulkan backend uploads. This is the toolkit's text
   --  layer -- an application supplies the font paths and the text commands and gets
   --  back a Guikit.Draw.Text_Render_Result; per-glyph fallback, monospace cell
   --  advance, box-fitted scaling and pixel snapping all happen here.

   --  Font file names in fallback order.
   package Font_Path_Vectors is new Ada.Containers.Indefinite_Vectors
     (Index_Type   => Positive,
      Element_Type => String);

   --  A loaded text renderer: a primary font, its fallback chain, and the shared
   --  glyph atlas. Limited because it owns a Textrender renderer.
   type Renderer is limited private;

   --  Whether Initialize has loaded a primary font into R.
   --
   --  @param R Renderer to inspect.
   --  @return True when R has a loaded primary font.
   function Loaded (R : Renderer) return Boolean;

   --  The version of the atlas content R holds now (see
   --  Guikit.Draw.Text_Render_Result.Atlas_Version). Glyphs built at another
   --  version index an atlas that has changed -- grown, emptied or reloaded
   --  -- and must be built again before they are drawn or uploaded.
   --
   --  @param R Renderer to inspect.
   --  @return Its current atlas version.
   function Atlas_Version (R : Renderer) return Natural;

   --  Load the monospace primary font and append the fallback chain into the
   --  same shared atlas. A missing or unloadable fallback is non-fatal (the
   --  primary already renders and the remaining fallbacks still apply).
   --  When Record_Coverage, a successful load records which Arabic
   --  presentation forms the fonts draw for Can_Draw_Form; a failed load
   --  records nothing, so the last good answer stands. Only the renderer
   --  that draws the application's laid-out text (the one its carets and
   --  clicks must agree with) should record: a renderer kept for anything
   --  else -- labels, previews -- passes False, so its fonts never change
   --  how other text is laid out. May be called from any task, though one
   --  renderer only from one at a time.
   --
   --  @param R Renderer to (re)initialize.
   --  @param Font_Path Monospace primary font path; "" fails.
   --  @param Fallback_Paths Fallback font paths, consulted in order.
   --  @param Pixel_Size Rasterization pixel size.
   --  @param Cell_Width Monospace cell width in pixels.
   --  @param Cell_Height Monospace cell height (the text line height).
   --  @param Atlas_Width Glyph atlas width in pixels.
   --  @param Atlas_Height Glyph atlas height in pixels.
   --  @param Options Glyph rasterization settings. The shader takes a single
   --  coverage channel, so this renderer always uses grayscale.
   --  @param Record_Coverage Whether R is the primary renderer whose fonts'
   --  presentation forms Can_Draw_Form answers for.
   --  @return The load status.
   function Initialize
     (R               : in out Renderer;
      Font_Path       : String;
      Fallback_Paths  : Font_Path_Vectors.Vector;
      Pixel_Size      : Positive := 16;
      Cell_Width      : Positive := 10;
      Cell_Height     : Positive := 20;
      Atlas_Width     : Positive := 1024;
      Atlas_Height    : Positive := 1024;
      Record_Coverage : Boolean := True;
      Options         : Textrender.Rendering_Options := (others => <>))
      return Guikit.Draw.Text_Render_Status;

   --  Record R's fonts as the ones Can_Draw_Form answers for, as a
   --  successful Initialize given Record_Coverage does: for a caller that
   --  keeps several loaded renderers and switches its primary one between
   --  them without loading again, so carets and clicks follow the fonts
   --  drawn with. Nothing when R is not loaded. May be called from any task,
   --  though R only from the one using it.
   --
   --  @param R Loaded renderer whose fonts' presentation forms to record.
   procedure Record_Drawable_Forms (R : Renderer);

   --  Whether the fonts last loaded successfully by an Initialize given
   --  Record_Coverage -- the application's primary renderer -- can draw
   --  Codepoint, as far as Guikit.Bidi's Arabic shaping asks: for a
   --  presentation form (U+FB50 .. U+FDFF, U+FE70 .. U+FEFF) it answers what
   --  Build_Glyphs' own query answers for that renderer; for any other code
   --  point, and before any such load, True. A failed load, and a load by a
   --  renderer not recording coverage, leave the answer as it was.
   --
   --  Build_Glyphs lays text out with its renderer's fonts, so a lam-alef
   --  pair the fonts have no ligature for is drawn as two letters.
   --  Initialize records the answer in Guikit.Bidi (Set_Drawable_Forms), and
   --  Guikit.Bidi's and Guikit.Text_Fields' caret subprograms ask it when
   --  given no Has_Glyph, so carets, clicks and arrow keys lay the text out
   --  the same way without the renderer at hand; passing Can_Draw_Form'Access
   --  explicitly is the same. It may be called from any task.
   --
   --  @param Codepoint A Unicode code point.
   --  @return Whether the loaded fonts draw it, for a presentation form.
   function Can_Draw_Form (Codepoint : Natural) return Boolean;

   --  Teach this renderer to decode the pictures some fonts hold instead of
   --  outlines, so emoji can be drawn in colour.
   --
   --  Decoding them means decoding PNG, which means an inflate implementation,
   --  and guikit does not have one and should not grow one for this -- so the
   --  caller supplies it. Without a decoder installed nothing changes: those
   --  codepoints fall back exactly as they do today.
   --
   --  @param R A loaded renderer.
   --  @param Extent Answers how big the image in these bytes is.
   --  @param Decode Decodes those bytes into RGBA pixels.
   procedure Set_Image_Decoder
     (R      : in out Renderer;
      Extent : Textrender.Image_Extent_Reader;
      Decode : Textrender.Image_Decoder);

   --  Rasterize a frame's text into glyph quads and atlas upload data.
   --
   --  Commands become the primary glyph layer and Overlay the overlay layer.
   --  Each command's glyphs advance one monospace cell per display unit, clipped
   --  to the command's box; Scale_To_Box fits and centres a single glyph in its
   --  box; Truncated/Italic follow the command's flags. Missing glyphs fall back
   --  to a '?' and are counted.
   --
   --  When the atlas is emptied to make room partway through, the frame is
   --  built again on the emptied atlas. If even that does not fit -- the
   --  frame needs more distinct glyphs than the whole atlas holds -- the
   --  glyphs placed before the last emptying are left out, since their cells
   --  now hold other glyphs; the glyphs returned are always drawn correctly.
   --
   --  @param R A loaded renderer.
   --  @param Commands The primary text commands.
   --  @param Overlay The overlay text commands.
   --  @param Levels Where the overlay's stacking levels end, Glyphs counting
   --    commands of Overlay; the result's Overlay_Levels are these with the
   --    glyphs those commands came to.
   --  @return Glyph quads plus the shared atlas the backend uploads.
   function Build_Glyphs
     (R        : in out Renderer;
      Commands : Guikit.Draw.Text_Command_Vectors.Vector;
      Overlay  : Guikit.Draw.Text_Command_Vectors.Vector;
      Levels   : Guikit.Draw.Overlay_Level_Vectors.Vector := Guikit.Draw.Overlay_Level_Vectors.Empty_Vector)
      return Guikit.Draw.Text_Render_Result;

   --  Build a frame of two text sizes: the commands marked Zoomed with
   --  Zoomed's font size and cell, the others with R's. The glyphs of both
   --  index one atlas, the two renderers' side by side, which Zoomed keeps
   --  until it next builds a frame.
   --
   --  @param R The renderer of the text at the usual size.
   --  @param Zoomed The renderer of the commands marked Zoomed; when it has
   --    no font, R draws them too.
   --  @param Commands Main-layer text commands.
   --  @param Overlay Overlay-layer text commands.
   --  @param Levels The overlay's stacking levels, as above.
   --  @return Glyph quads and the joined atlas to upload.
   function Build_Glyphs
     (R        : in out Renderer;
      Zoomed   : in out Renderer;
      Commands : Guikit.Draw.Text_Command_Vectors.Vector;
      Overlay  : Guikit.Draw.Text_Command_Vectors.Vector;
      Levels   : Guikit.Draw.Overlay_Level_Vectors.Vector := Guikit.Draw.Overlay_Level_Vectors.Empty_Vector)
      return Guikit.Draw.Text_Render_Result;

   --  Build a frame of up to three text sizes: the commands marked Large
   --  with Large's font size and cell, the others as above. The glyphs of all
   --  index one atlas, which Large keeps until it next builds a frame.
   --
   --  @param R The renderer of the text at the usual size.
   --  @param Zoomed The renderer of the commands marked Zoomed; R itself, or
   --    one without a font, where there is no such size.
   --  @param Large The renderer of the commands marked Large; when it has no
   --    font, or there are none, the others draw them.
   --  @param Commands Main-layer text commands.
   --  @param Overlay Overlay-layer text commands.
   --  @param Levels The overlay's stacking levels, as above.
   --  @return Glyph quads and the joined atlas to upload.
   function Build_Glyphs
     (R        : in out Renderer;
      Zoomed   : in out Renderer;
      Large    : in out Renderer;
      Commands : Guikit.Draw.Text_Command_Vectors.Vector;
      Overlay  : Guikit.Draw.Text_Command_Vectors.Vector;
      Levels   : Guikit.Draw.Overlay_Level_Vectors.Vector := Guikit.Draw.Overlay_Level_Vectors.Empty_Vector)
      return Guikit.Draw.Text_Render_Result;

   --  The version of the joined atlas Zoomed keeps, as Atlas_Version is of
   --  a renderer's own.
   --
   --  @param Zoomed The renderer a frame of several sizes was built with last:
   --    its Large where it has text of that size, else its Zoomed.
   --  @return Its version; 0 when it keeps none.
   function Joined_Version (Zoomed : Renderer) return Natural;

private

   --  Owned alpha pixels of a combined font atlas.
   type Pixels_Access is access Textrender.Alpha_Buffer;

   --  Two renderers' atlases side by side, and the versions they had.
   --
   --  @field Pixels Contiguous coverage data.
   --  @field Version Revision of the combined pixels.
   --  @field Of_Plain Revision of the normal-size source.
   --  @field Of_Zoomed Revision of the enlarged source.
   --  @field Width Combined width in pixels.
   --  @field Height Combined height in pixels.
   type Joined_Atlas is new Ada.Finalization.Limited_Controlled with record
      Pixels        : Pixels_Access;
      Version       : Natural := 0;
      Of_Plain      : Natural := 0;
      Of_Zoomed     : Natural := 0;
      Width, Height : Natural := 0;
   end record;

   --  Free the combined glyph texture when its owner leaves scope.
   --
   --  @param Atlas Combined texture storage to release.
   overriding procedure Finalize (Atlas : in out Joined_Atlas);

   --  Font resources and cached glyph measurements.
   --
   --  @field Backend Rasterizer and font state.
   --  @field Is_Loaded Whether font loading succeeded.
   --  @field Cell_Width Advance per cell in pixels.
   --  @field Cell_Height Height of a text row in pixels.
   --  @field Atlas_Width Glyph texture width in pixels.
   --  @field Atlas_Height Glyph texture height in pixels.
   --  @field Joined Cached two-size glyph texture.
   --  @field Pixel_Size Pixels to the em the glyphs are drawn at.
   --  @field Words The words of joined scripts shaped with its fonts.
   --  @field Rare_Sought The rare scripts whose font has been looked for.
   type Renderer is limited record
      Backend      : Textrender.Renderer;
      Is_Loaded    : Boolean := False;
      Cell_Width   : Positive := 10;
      Cell_Height  : Positive := 20;
      Atlas_Width  : Positive := 1024;
      Atlas_Height : Positive := 1024;
      --  Which content the atlas holds; see Text_Render_Result.Atlas_Version.
      Atlas_Version : Natural := 0;
      Joined        : Joined_Atlas;
      Pixel_Size    : Positive := 16;
      Words         : Guikit.Complex_Text.Shaper;
      Rare_Sought   : Guikit.Rare_Scripts.Block_Flags := [others => False];
   end record;

end Guikit.Text;
