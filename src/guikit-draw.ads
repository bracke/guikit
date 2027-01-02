with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Interfaces;
with System;

with Guikit.Shared_Bytes;

--  Renderer-agnostic draw model.
--
--  This package holds the generic visual primitives a frame is built from
--  (colors, rectangles, text, icons, glyphs, accessibility nodes) together
--  with the pure helpers that resolve palette colors and parse bundled icon
--  assets. It has no dependency on any file-manager domain package, so the
--  renderer and its backends can share these types without coupling to the
--  application model.
package Guikit.Draw is
   --  Unbounded text used by draw-model records. Defined here so the draw model
   --  stays independent of any application domain package.
   subtype UString is Ada.Strings.Unbounded.Unbounded_String;

   --  Raw pixel/byte buffer, for building image bytes before they are shared
   --  (Guikit.Shared_Bytes) into a draw command.
   package Byte_Vectors renames Guikit.Shared_Bytes.Byte_Vectors;

   --  Semantic colour slots resolved by the active palette at draw time.
   --
   --  @enum Canvas_Color Outer canvas background.
   --  @enum Toolbar_Color Toolbar surface.
   --  @enum Bottom_Bar_Color Bottom bar surface.
   --  @enum Main_Color Main content background.
   --  @enum Alternate_Row_Color Stripe behind alternate rows.
   --  @enum Pane_Color Auxiliary pane surface.
   --  @enum Input_Color Editable field surface.
   --  @enum Input_Error_Color Field with invalid input.
   --  @enum Selection_Color Selected range background.
   --  @enum Selected_Item_Color Selected item fill.
   --  @enum Hover_Color Pointer hover feedback.
   --  @enum Hovered_Item_Color Item under the pointer.
   --  @enum Pressed_Color Control held down.
   --  @enum Border_Color Outline and separator strokes.
   --  @enum Text_Color Normal foreground.
   --  @enum Muted_Text_Color Secondary text.
   --  @enum Error_Text_Color Error message foreground.
   --  @enum Disabled_Text_Color Unavailable control caption.
   --  @enum Icon_Folder_Color Folder icon tint.
   --  @enum Icon_Folder_Back_Color Folder icon's back panel, behind its front.
   --  @enum Icon_Folder_Paper_Color Sheet of paper in a folder icon.
   --  @enum Icon_Document_Color Document icon tint.
   --  @enum Icon_Program_Color Executable icon tint.
   --  @enum Icon_Generic_Color Fallback icon tint.
   --  @enum Accent_Gold_Color Gold accent.
   --  @enum Accent_Red_Color Red accent.
   --  @enum Accent_Orange_Color Orange accent.
   --  @enum Accent_Yellow_Color Yellow accent.
   --  @enum Accent_Green_Color Green accent.
   --  @enum Accent_Blue_Color Blue accent.
   --  @enum Accent_Purple_Color Purple accent.
   --  @enum Accent_Gray_Color Neutral grey accent.
   --  @enum Marquee_Color Drag selection rectangle.
   --  @enum Modal_Backdrop_Color Dimming layer behind a modal.
   --  @enum Shadow_Color Shadow around raised content.
   --  @enum Overlay_Color Floating panel surface.
   --  @enum Diff_Removed_Strong_Color Emphasis within removed text.
   --  @enum Diff_Added_Color Inserted line background.
   --  @enum Diff_Added_Strong_Color Emphasis within inserted text.
   --  @enum Syntax_Text_Color Unclassified source text.
   --  @enum Syntax_Keyword_Color Reserved words.
   --  @enum Syntax_Comment_Color Source comments.
   --  @enum Syntax_Literal_Color String and character literals.
   --  @enum Syntax_Number_Color Numeric tokens.
   --  @enum Syntax_Tag_Color Markup names.
   --  @enum Syntax_Failure_Color Errors in highlighted output.
   --  @enum Syntax_Caution_Color Warnings in highlighted output.
   --  @enum Syntax_Selection_Color Selected source range.
   --  @enum Syntax_Match_Color Search hit in highlighted text.
   --  @enum Syntax_Shade_Color Ground of code within a text.
   type Render_Color is
     (Canvas_Color,
      Toolbar_Color,
      Bottom_Bar_Color,
      Main_Color,
      Alternate_Row_Color,
      Pane_Color,
      Input_Color,
      Input_Error_Color,
      Selection_Color,
      Selected_Item_Color,
      --  Behind a place a search found, apart from what is selected.
      Match_Color,
      Hover_Color,
      Hovered_Item_Color,
      Pressed_Color,
      Border_Color,
      Text_Color,
      Muted_Text_Color,
      Error_Text_Color,
      Disabled_Text_Color,
      Icon_Folder_Color,
      Icon_Folder_Back_Color,
      Icon_Folder_Paper_Color,
      Icon_Document_Color,
      Icon_Program_Color,
      Icon_Generic_Color,
      Accent_Gold_Color,
      Accent_Red_Color,
      Accent_Orange_Color,
      Accent_Yellow_Color,
      Accent_Green_Color,
      Accent_Blue_Color,
      Accent_Purple_Color,
      Accent_Gray_Color,
      Marquee_Color,
      Modal_Backdrop_Color,
      Shadow_Color,
      Overlay_Color,
      --  A diff view's tints (Guikit.Diff_View): a removed or changed line
      --  on the left, an added or changed one on the right, and the part of
      --  a changed line that differs.
      Diff_Removed_Color,
      Diff_Removed_Strong_Color,
      Diff_Added_Color,
      Diff_Added_Strong_Color,
      --  A text preview's (Guikit.Text_Preview): its page, its text by what
      --  a run of it is (Guikit.Code_Highlight), and what is selected and
      --  found in it. The theme's own colors, or a syntax theme's.
      Syntax_Background_Color,
      Syntax_Text_Color,
      Syntax_Keyword_Color,
      Syntax_Comment_Color,
      Syntax_Literal_Color,
      Syntax_Number_Color,
      Syntax_Tag_Color,
      Syntax_Failure_Color,
      Syntax_Caution_Color,
      Syntax_Selection_Color,
      Syntax_Match_Color,
      Syntax_Shade_Color);

   --  The roles a syntax theme colors.
   subtype Syntax_Color is Render_Color range Syntax_Background_Color .. Syntax_Shade_Color;

   --  Selectable color palettes. Theme_Dark is the default. Theme_High_Contrast
   --  uses a dedicated dark, strongly separated palette and takes precedence
   --  over Theme_Light when both preferences are enabled.
   --
   --  @enum Theme_Dark Dark surfaces with light foregrounds.
   --  @enum Theme_Light Light surfaces with dark foregrounds.
   --  @enum Theme_High_Contrast Palette favouring maximum contrast.
   type Theme_Kind is (Theme_Dark, Theme_Light, Theme_High_Contrast);

   --  Resolved sRGB color with straight alpha. Channels are in 0.0 .. 1.0.
   --
   --  @field R Red intensity.
   --  @field G Green intensity.
   --  @field B Blue intensity.
   --  @field A Opacity from transparent to opaque.
   type Palette_Color is record
      R : Float := 0.0;
      G : Float := 0.0;
      B : Float := 0.0;
      A : Float := 1.0;
   end record;

   --  A whole palette: the color each role resolves to.
   type Palette is array (Render_Color) of Palette_Color;

   --  Have Theme resolve to Colors from now on, in place of guikit's own
   --  palette for it, until Restore_Palette: for an application's own
   --  palette (a reader's sepia page, say) drawn as one of the themes.
   --  Process-wide; call it between frames, from the task that draws.
   --
   --  @param Theme The theme whose colors are replaced.
   --  @param Colors The colors it resolves to instead.
   procedure Replace_Palette (Theme : Theme_Kind; Colors : Palette);

   --  Give Theme guikit's own palette again.
   --
   --  @param Theme The theme whose colors were replaced.
   procedure Restore_Palette (Theme : Theme_Kind);

   --  A number that changes each time a palette is replaced or restored,
   --  so a renderer that keeps colors resolved knows to resolve them again.
   --
   --  @return The current palette version.
   function Palette_Version return Natural;

   --  The color schemes a text preview can be drawn in: the application
   --  theme's own colors, or a well-known scheme with a page of its own,
   --  whatever the theme around it.
   --
   --  @enum Application_Colors Inherit the active application palette.
   --  @enum Solarized_Dark Solarized on a dark background.
   --  @enum Solarized_Light Solarized on a light background.
   --  @enum Monokai Monokai syntax palette.
   --  @enum Github_Dark GitHub dark syntax palette.
   --  @enum Github_Light GitHub light syntax palette.
   type Syntax_Theme is
     (Application_Colors, Solarized_Dark, Solarized_Light, Monokai, Github_Dark, Github_Light);

   --  Have the Syntax_Color roles resolve to Theme's colors from now on, in
   --  every window. Process-wide, as Replace_Palette; nothing happens when
   --  Theme is in use already, so it can be called for each frame.
   --
   --  @param Theme The scheme to draw text previews in.
   procedure Use_Syntax_Theme (Theme : Syntax_Theme);

   --  Return the sRGB color a role resolves to under a palette theme: a
   --  replaced palette's (Replace_Palette), else guikit's own; a
   --  Syntax_Color the syntax theme's in use (Use_Syntax_Theme), else that
   --  of the role it stands for in the palette.
   --
   --  @param Role Semantic color role to resolve.
   --  @param Theme Active palette theme.
   --  @return sRGB channel values (0.0 .. 1.0) with straight alpha.
   function Color_For
     (Role  : Render_Color;
      Theme : Theme_Kind := Theme_Dark)
      return Palette_Color;

   --  Palette entries available to shapes in an icon definition.
   --
   --  @enum Icon_Asset_Base Main fill selected by the command.
   --  @enum Icon_Asset_Accent Contrasting highlight.
   --  @enum Icon_Asset_Border Outline colour.
   --  @enum Icon_Asset_Muted Secondary low-emphasis fill.
   --  @enum Icon_Asset_Second A second accent, where one colour does not say it.
   type Icon_Asset_Color_Role is
     (Icon_Asset_Base,
      Icon_Asset_Accent,
      Icon_Asset_Border,
      Icon_Asset_Muted,
      Icon_Asset_Second);

   --  Filled rectangle in the icon's logical grid.
   --
   --  @field Grid_X Left edge in grid units.
   --  @field Grid_Y Top edge in grid units.
   --  @field Grid_W Horizontal span in grid units.
   --  @field Grid_H Vertical span in grid units.
   --  @field Role Fill colour role.
   type Icon_Asset_Rect is record
      Grid_X : Natural := 0;
      Grid_Y : Natural := 0;
      Grid_W : Natural := 0;
      Grid_H : Natural := 0;
      Role   : Icon_Asset_Color_Role := Icon_Asset_Base;
   end record;

   --  Rectangular shapes in asset drawing order.
   package Icon_Asset_Rect_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Icon_Asset_Rect);

   --  A filled triangle in grid units, for diagonals the rectangles cannot draw
   --  (folded corners, folder tabs, pointed shapes). Vertices lie on 0 .. Grid.
   --
   --  @field X1 Horizontal coordinate of vertex 1 in grid units.
   --  @field Y1 Vertical coordinate of vertex 1 in grid units.
   --  @field X2 Horizontal coordinate of vertex 2 in grid units.
   --  @field Y2 Vertical coordinate of vertex 2 in grid units.
   --  @field X3 Horizontal coordinate of vertex 3 in grid units.
   --  @field Y3 Vertical coordinate of vertex 3 in grid units.
   --  @field Role Fill role from the icon palette.
   type Icon_Asset_Tri is record
      X1, Y1, X2, Y2, X3, Y3 : Natural := 0;
      Role                   : Icon_Asset_Color_Role := Icon_Asset_Base;
   end record;

   --  Triangular shapes in asset drawing order.
   package Icon_Asset_Tri_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Icon_Asset_Tri);

   --  Parsed vector icon definition and its grid dimensions.
   --
   --  @field Valid Whether parsing produced a drawable asset.
   --  @field Name Asset identifier.
   --  @field Grid Logical grid size.
   --  @field Rectangles Filled rectangles in grid coordinates.
   --  @field Triangles Filled triangles in grid coordinates.
   type Icon_Asset is record
      Valid      : Boolean := False;
      Name       : UString;
      Grid       : Positive := 16;
      Rectangles : Icon_Asset_Rect_Vectors.Vector;
      Triangles  : Icon_Asset_Tri_Vectors.Vector;
   end record;

   --  The icon definition format's name. A definition's first line is the
   --  name alone or after a producer's prefix and a hyphen (an application
   --  may tag its files "<app>-icon-v1"); the parser accepts either.
   Icon_Format_Name : constant String := "icon-v1";

   --  Return the shape definition for an icon and theme from the source the
   --  host registered (see Set_Icon_Asset_Source). Guikit has no icons of its
   --  own: the result is an empty string when no source is registered or the
   --  source has no such icon.
   --
   --  @param Icon_Id Icon identifier the host defines.
   --  @param Theme_Name Icon theme identifier the host defines.
   --  @return Icon shape definition, or an empty string when none exists.
   function Icon_Asset_Text
     (Icon_Id    : String;
      Theme_Name : String)
      return String;

   --  A source of icon shape definitions supplied by the host (e.g. reading its
   --  bundled icon files from disk). It returns the definition for
   --  (Icon_Id, Theme_Name) or "" when it has none.
   --
   --  @param Icon_Id Host identifier of the requested asset.
   --  @param Theme_Name Requested icon theme.
   --  @return Definition text or an empty string for a missing asset.
   type Icon_Asset_Source is access function
     (Icon_Id    : String;
      Theme_Name : String)
      return String;

   --  Register (or clear, with null) the icon-definition source.
   --
   --  @param Source Definition provider, or null for no icon definitions.
   procedure Set_Icon_Asset_Source (Source : Icon_Asset_Source);

   --  Parse an icon definition (see Icon_Format_Name) into rasterizable
   --  rectangle and triangle commands.
   --
   --  @param Content Icon asset text.
   --  @return Parsed icon asset; Valid is False when the text is malformed.
   function Parse_Icon_Asset
     (Content : String)
      return Icon_Asset;

   --  Fill an axis-aligned box in framebuffer coordinates.
   --
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   --  @field Color Palette entry for the primitive.
   type Rectangle_Command is record
      X      : Natural := 0;
      Y      : Natural := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
      Color  : Render_Color := Canvas_Color;
   end record;

   --  Filled boxes in submission order.
   package Rectangle_Command_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Rectangle_Command);

   --  Fill a triangle specified by its three framebuffer vertices.
   --
   --  @field X1 Horizontal coordinate of vertex 1 in pixels.
   --  @field Y1 Vertical coordinate of vertex 1 in pixels.
   --  @field X2 Horizontal coordinate of vertex 2 in pixels.
   --  @field Y2 Vertical coordinate of vertex 2 in pixels.
   --  @field X3 Horizontal coordinate of vertex 3 in pixels.
   --  @field Y3 Vertical coordinate of vertex 3 in pixels.
   --  @field Color Palette entry for the primitive.
   type Triangle_Command is record
      X1    : Float := 0.0;
      Y1    : Float := 0.0;
      X2    : Float := 0.0;
      Y2    : Float := 0.0;
      X3    : Float := 0.0;
      Y3    : Float := 0.0;
      Color : Render_Color := Canvas_Color;
   end record;

   --  Filled triangles in submission order.
   package Triangle_Command_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Triangle_Command);

   --  Text_Command.Cut_Columns' default: no cut chosen by the caller.
   Auto_Cut : constant Natural := Natural'Last;

   --  A run of text to draw in the box at X, Y, Width by Height, clipped to
   --  it. A command with Width 0 draws nothing (Guikit.Text.Build_Glyphs
   --  skips it): an application that draws some text itself still gives
   --  the box its real width when Build_Glyphs is to draw it.
   --
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Available line width in pixels.
   --  @field Height Available line height in pixels.
   --  @field Text UTF-8 content to render.
   --  @field Color Foreground palette entry.
   --  @field Truncated Whether the content was shortened to fit.
   --  @field Scale_To_Box Scale the text to the destination box.
   --  @field Italic Request an italic face.
   type Text_Command is record
      X      : Natural := 0;
      Y      : Natural := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
      Text   : UString;
      Color  : Render_Color := Text_Color;
      Truncated : Boolean := False;
      Scale_To_Box : Boolean := False;
      Italic : Boolean := False;
      --  Draw the text against the box's right edge rather than its left:
      --  what a label's box mirrored for a right-to-left layout (Mirror)
      --  asks, so the text still starts where the box does.
      Align_End : Boolean := False;
      --  The text is a symbol pointing one way -- a breadcrumb's separator
      --  ('>'), an arrow -- rather than words: a frame mirrored for a
      --  right-to-left layout (Guikit.Mirroring.Mirror) draws a one-character
      --  symbol as its mirror image ('<'). Text a user typed or reads (a
      --  query, a value, a name) leaves it False and is shown as it is.
      Mirror_Glyph : Boolean := False;
      --  Text laid out by Guikit.Bidi only (Guikit.Bidi.Needs_Layout): how
      --  many display cells of the laid-out text are cut off its left side,
      --  so the box shows the cells after them. Auto_Cut, the default, cuts
      --  a right-to-left paragraph too long for its box on the left, so its
      --  start shows, and a left-to-right one not at all
      --  (Guikit.Bidi.Cut_Columns). A text field scrolled to keep its caret
      --  in view passes its view's cut (Guikit.Text_Fields.View.Cut_Columns).
      --  Text that needs no layout ignores it.
      Cut_Columns : Natural := Auto_Cut;
      --  When not 0, the frame row the text stops at: glyphs below it are
      --  not drawn and one crossing it is cut there (a list's last row,
      --  half in view above a bar). Guikit.Widgets.Cut_Below sets it.
      Clip_Bottom : Natural := 0;
      --  Drawn at the frame's second text size, by the renderer Build_Glyphs
      --  is given for it (Guikit.Text): a zoomed document beside controls
      --  that keep their size.
      Zoomed : Boolean := False;
      --  Drawn at the frame's size for headings, by the renderer Build_Glyphs
      --  is given for it, whether Zoomed or not.
      Large : Boolean := False;
      --  Drawn bold: each glyph a second time beside itself, so a word takes
      --  the cells it always does.
      Bold : Boolean := False;
   end record;

   --  Text runs awaiting layout and glyph generation.
   package Text_Command_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Text_Command);

   --  Text to display when the pointer lies inside a trigger rectangle.
   --
   --  @field X Left edge of the trigger in pixels.
   --  @field Y Top edge of the trigger in pixels.
   --  @field Width Trigger width in pixels.
   --  @field Height Trigger height in pixels.
   --  @field Text Help text shown on hover.
   type Tooltip_Command is record
      X      : Natural := 0;
      Y      : Natural := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
      Text   : UString;
   end record;

   --  Tooltip triggers collected while building a frame.
   package Tooltip_Command_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Tooltip_Command);

   --  What the backend does with an icon command. An Atlas_Icon is drawn by
   --  the backend from its icon atlas: the asset its Icon_Id names, or the
   --  pixels it carries. A Placed_Icon the consumer has already drawn itself
   --  (with rectangles and triangles): the command only records where the
   --  icon is, and the backend neither rasterizes nor draws it.
   --
   --  @enum Atlas_Icon Sample an atlas tile for this icon.
   --  @enum Placed_Icon Record a placement already drawn by the caller.
   type Icon_Class is (Atlas_Icon, Placed_Icon);

   --  An opaque 8-bit sRGB colour, as the backend rasterizes asset icons in.
   --
   --  @field R Red byte.
   --  @field G Green byte.
   --  @field B Blue byte.
   type Icon_Rgb is record
      R : Interfaces.Unsigned_8 := 0;
      G : Interfaces.Unsigned_8 := 0;
      B : Interfaces.Unsigned_8 := 0;
   end record;

   --  The colour an asset's base-role shapes are rasterized in unless its
   --  command names another: a neutral grey.
   Default_Icon_Base_Color : constant Icon_Rgb := (R => 184, G => 190, B => 198);

   --  The colour an asset's accent-role shapes are rasterized in unless its
   --  command names another: a blue.
   Default_Icon_Accent_Color : constant Icon_Rgb := (R => 57, G => 127, B => 218);

   --  The colour an asset's border-role shapes are rasterized in unless its
   --  command names another: nearly black.
   Default_Icon_Border_Color : constant Icon_Rgb := (R => 30, G => 35, B => 42);

   --  The opaque colour a palette role resolves to under a theme, as an icon
   --  command's Base_Color: a folder asset rasterized in the theme's folder
   --  blue, say. The backend keys an asset's atlas tile by its base colour,
   --  so a theme change draws fresh tiles rather than reusing stale ones.
   --
   --  @param Role Semantic color role to resolve.
   --  @param Theme Active palette theme.
   --  @return The role's colour with each channel rounded to 0 .. 255; its
   --    alpha is dropped.
   function Icon_Rgb_For
     (Role  : Render_Color;
      Theme : Theme_Kind := Theme_Dark)
      return Icon_Rgb;

   --  A half-open rectangle in framebuffer pixels. An image may extend
   --  outside the framebuffer on any side. An empty clip draws nothing.
   --
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   type Image_Rectangle is record
      X, Y          : Integer := 0;
      Width, Height : Natural := 0;
   end record;

   --  Immutable, tightly packed top-down RGBA8 with straight alpha. The
   --  full image maps to Destination. Clip and framebuffer bounds trim
   --  that mapping without changing its scale. Reuse Pixels when moving
   --  an image to retain its upload identity.
   --
   --  @field Pixels Shared top-down RGBA8 pixels.
   --  @field Width Source width in pixels.
   --  @field Height Source height in pixels.
   --  @field Destination Unclipped framebuffer placement.
   --  @field Clip Visible framebuffer region.
   type Image_Quad is record
      Pixels        : Guikit.Shared_Bytes.Bytes;
      Width, Height : Positive;
      Destination   : Image_Rectangle;
      Clip          : Image_Rectangle;
   end record;

   --  Clipped bitmap placements in drawing order.
   package Image_Quad_Vectors is new Ada.Containers.Vectors (Positive, Image_Quad);

   --  Placement and source of an icon, thumbnail or colour glyph.
   --
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Size Default side length in pixels.
   --  @field Icon_Id Asset name for icon lookup.
   --  @field Theme_Name Theme passed to the icon provider.
   --  @field Thumbnail_Width Source bitmap width in pixels.
   --  @field Thumbnail_Height Source bitmap height in pixels.
   --  @field Draw_Height Destination height in pixels, zero to use Size.
   --  @field Accent_Color Colour of the asset's accent shapes.
   --  @field Border_Color Colour of the asset's border shapes.
   type Icon_Command is record
      X          : Natural := 0;
      Y          : Natural := 0;
      Size       : Natural := 0;
      Icon_Id    : UString;
      Theme_Name : UString;
      Thumbnail_Width  : Natural := 0;
      Thumbnail_Height : Natural := 0;
      --  Shared: a frame rebuild passes an item's thumbnail on, not a copy.
      Thumbnail_Pixels : Guikit.Shared_Bytes.Bytes;
      --  When True, the icon is composited in the overlay layer (after the main
      --  grid's icons and text), so it sits on top of an opaque overlay panel
      --  such as Quick Look rather than under the grid content.
      Overlay          : Boolean := False;
      --  Explicit on-screen draw size. When zero the icon is drawn Size x Size
      --  (square, as grid icons are); a large non-square image preview sets these
      --  to draw undistorted at its aspect ratio.
      Draw_Width       : Natural := 0;
      Draw_Height      : Natural := 0;
      --  Icons carrying their own pixels get their own atlas tile, because a
      --  thumbnail belongs to one file. Set this when they do not: icons naming
      --  the same identity here share one tile however many of them there are.
      --  A colour glyph does that -- the same emoji twice is one picture.
      Shared_Tile_Id   : UString;
      --  A small picture standing in for a large one not there yet: enlarged
      --  smoothly, where a picture over the grid is otherwise shown pixel by
      --  pixel.
      Smooth           : Boolean := False;
      --  Whether the backend draws the icon at all (see Icon_Class).
      Class            : Icon_Class := Atlas_Icon;
      --  The colours the asset's base, accent and border shapes are
      --  rasterized in; the muted role keeps the backend's fixed colour. The
      --  consumer picks them (a folder may be blue, a document grey): the
      --  backend knows no icon names.
      Base_Color       : Icon_Rgb := Default_Icon_Base_Color;
      Accent_Color     : Icon_Rgb := Default_Icon_Accent_Color;
      Border_Color     : Icon_Rgb := Default_Icon_Border_Color;
      --  When not 0, the frame row the icon stops at: it is cut there, as
      --  Text_Command.Clip_Bottom cuts text.
      Clip_Bottom      : Natural := 0;
      --  Of a picture scrolled past its box's top edge: the pixels, as it is
      --  drawn, left out above Y. Draw_Height is still its whole height.
      Skip_Top         : Natural := 0;
      --  Generated overlay glyphs belong to the level of their text command.
      --  Zero for regular icons, whose order follows Overlay_Level.Icons.
      Glyph_Level      : Natural := 0;
   end record;

   --  Icon placements in frame order.
   package Icon_Command_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Icon_Command);

   --  What a node is, in the terms a screen reader speaks; Guikit.Accessibility
   --  maps each to an A11y role. A Text_Area is a multi-line text input.
   --
   --  @enum Role_Window Top-level application window.
   --  @enum Role_Toolbar Group of frequently used actions.
   --  @enum Role_Button Activatable command.
   --  @enum Role_Text_Input Single-line editor.
   --  @enum Role_List Collection of selectable entries.
   --  @enum Role_List_Item One entry in a list.
   --  @enum Role_Table Data arranged in columns and rows.
   --  @enum Role_Table_Row One horizontal group of cells.
   --  @enum Role_Pane Distinct region of a window.
   --  @enum Role_Dialog Secondary interaction window.
   --  @enum Role_Heading Section title.
   --  @enum Role_Status Application status message.
   --  @enum Role_Check_Box Independent on or off choice.
   --  @enum Role_Menu_Bar Top-level menu group.
   --  @enum Role_Menu Collection of menu commands.
   --  @enum Role_Menu_Item Individual menu command.
   --  @enum Role_Tab_List Group of page selectors.
   --  @enum Role_Tab Selector for one page.
   --  @enum Role_Static_Text Read-only label.
   --  @enum Role_Text_Area Multiline editor.
   --  @enum Role_Progress_Bar Completion indicator.
   --  @enum Role_Combo_Box Field with a list of choices.
   --  @enum Role_Document Readable document content.
   --  @enum Role_Link Navigable reference.
   --  @enum Role_Image Non-text graphic.
   --  @enum Role_Slider Value controlled along a track.
   --  @enum Role_Spin_Button Numeric value with increment and decrement controls.
   type Accessibility_Role is
     (Role_Window,
      Role_Toolbar,
      Role_Button,
      Role_Text_Input,
      Role_List,
      Role_List_Item,
      Role_Table,
      Role_Table_Row,
      Role_Pane,
      Role_Dialog,
      Role_Heading,
      Role_Status,
      Role_Check_Box,
      Role_Menu_Bar,
      Role_Menu,
      Role_Menu_Item,
      Role_Tab_List,
      Role_Tab,
      Role_Static_Text,
      Role_Text_Area,
      Role_Progress_Bar,
      Role_Combo_Box,
      Role_Document,
      Role_Link,
      Role_Image,
      Role_Slider,
      Role_Spin_Button);

   --  A region a frame shows, for the screen reader: its role, its rectangle
   --  in framebuffer pixels, its name and description, and its state.
   --  Selected is the chosen item of a list, table or tab list, a pressed
   --  button, a ticked check box, or a combo box whose list is open; Focused
   --  marks the node holding the keyboard focus (the first such node is the
   --  tree's focus).
   --
   --  @field Role Semantic control type.
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Horizontal extent in pixels.
   --  @field Height Vertical extent in pixels.
   --  @field Name Label announced by a screen reader.
   --  @field Description Supplementary explanation.
   --  @field Enabled Whether the control accepts input.
   --  @field Selected Whether the control is selected or checked.
   --  @field Focused Whether the control has keyboard focus.
   type Accessibility_Node is record
      Role        : Accessibility_Role := Role_Pane;
      X           : Natural := 0;
      Y           : Natural := 0;
      Width       : Natural := 0;
      Height      : Natural := 0;
      Name        : UString;
      Description : UString;
      Enabled     : Boolean := True;
      Selected    : Boolean := False;
      Focused     : Boolean := False;
   end record;

   --  Visible controls in screen-reader traversal order.
   package Accessibility_Node_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Accessibility_Node);

   --  One line of accessible text and its bounds in the frame.
   --
   --  @field First Character offset of the start of this line.
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   type Accessibility_Line is record
      First  : Natural := 0;
      X, Y   : Integer := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   --  Line boxes in reading order within accessible content.
   package Accessibility_Line_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Accessibility_Line);

   --  What a screen reader reads of a node beyond its name, kept beside the
   --  nodes (detail N belongs to node N) so a node's aggregate stays as it
   --  was: the text a paragraph or heading shows, UTF-8, read by character,
   --  word, sentence or line; the caret's offset in it in characters (-1:
   --  none) and a selected run [Selection_First, Selection_Last) (empty:
   --  none); a heading's level (1 outermost, 0 none); and the value a
   --  setting shows.
   --
   --  @field Has_Content Whether Content is supplied.
   --  @field Content Readable UTF-8 text.
   --  @field Caret Character offset or -1 for no caret.
   --  @field Selection_First First selected character offset.
   --  @field Selection_Last Exclusive end of selection.
   --  @field Level Heading depth, zero for no level.
   --  @field Value Current setting as readable text.
   type Accessibility_Detail is record
      Has_Content     : Boolean := False;
      Content         : UString;
      Caret           : Integer := -1;
      Selection_First : Natural := 0;
      Selection_Last  : Natural := 0;
      Level           : Natural := 0;
      Value           : UString;
      --  The lines Content is laid out in, in order; none: one line, drawn
      --  where the node is.
      Lines           : Accessibility_Line_Vectors.Vector;
   end record;

   --  Optional extended information indexed like the frame's nodes.
   package Accessibility_Detail_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Accessibility_Detail);

   --  Destination box and texture coordinates for a rasterized character.
   --
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   --  @field U0 Normalized left texture coordinate at layout time.
   --  @field V0 Normalized top texture coordinate at layout time.
   --  @field U1 Normalized right texture coordinate at layout time.
   --  @field V1 Normalized bottom texture coordinate at layout time.
   --  @field Color Palette entry for the primitive.
   --  @field Codepoint Unicode character represented by this glyph.
   --  @field Atlas_Y Top row in the glyph atlas, in pixels.
   --  @field Atlas_W Glyph width in atlas pixels.
   --  @field Atlas_H Glyph height in atlas pixels.
   type Glyph_Command is record
      X         : Float := 0.0;
      Y         : Float := 0.0;
      Width     : Float := 0.0;
      Height    : Float := 0.0;
      U0        : Float := 0.0;
      V0        : Float := 0.0;
      U1        : Float := 0.0;
      V1        : Float := 0.0;
      Color     : Render_Color := Text_Color;
      Codepoint : Natural := 0;
      --  Where the glyph sits in the atlas, in its pixels; 0 wide when not
      --  known. The atlas can grow taller, so a backend takes U and V from
      --  this and the atlas's size when it draws, not from U0 .. V1.
      Atlas_X   : Natural := 0;
      Atlas_Y   : Natural := 0;
      Atlas_W   : Natural := 0;
      Atlas_H   : Natural := 0;
   end record;

   --  Positioned glyphs in drawing order.
   package Glyph_Command_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Glyph_Command);

   --  Stable window layout geometry shared by the renderer and its backends.
   --
   --  Pure pixel measurements (widths, heights, and pane origins) with no
   --  dependency on any application domain type, so a rendering backend can
   --  normalize frame coordinates without coupling to Files.Rendering.
   --
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   --  @field Toolbar_Height Height of the toolbar in pixels.
   --  @field Bottom_Bar_Height Height of the bottom bar in pixels.
   --  @field Main_X Left edge of the main content area in pixels.
   --  @field Main_Y Top edge of the main content area in pixels.
   --  @field Main_Width Width of the main content area in pixels.
   --  @field Main_Height Height of the main content area in pixels.
   --  @field Info_Pane_Width Width of the info pane in pixels.
   --  @field Command_X Left edge of the command area in pixels.
   --  @field Command_Y Top edge of the command area in pixels.
   --  @field Command_Width Width of the command area in pixels.
   --  @field Command_Height Height of the command area in pixels.
   type Layout_Metrics is record
      Width             : Natural := 0;
      Height            : Natural := 0;
      Toolbar_Height    : Natural := 0;
      Bottom_Bar_Height : Natural := 0;
      Main_X            : Natural := 0;
      Main_Y            : Natural := 0;
      Main_Width        : Natural := 0;
      Main_Height       : Natural := 0;
      Info_Pane_Width   : Natural := 0;
      Command_X         : Natural := 0;
      Command_Y         : Natural := 0;
      Command_Width     : Natural := 0;
      Command_Height    : Natural := 0;
      --  The line height the layout was made for; chrome sizes scale with it
      --  (Guikit.Layout.Scaled).
      Line_Height       : Positive := 20;
   end record;

   --  Outcome of rasterizing a frame's text through the textrender backend.
   --
   --  @enum Text_Render_Success Glyph layout completed.
   --  @enum Text_Render_Font_Load_Failed Loading the requested font failed.
   --  @enum Text_Render_Font_Not_Loaded No font is available for layout.
   --  @enum Text_Render_Glyph_Failed A glyph could not be produced.
   type Text_Render_Status is
     (Text_Render_Success,
      Text_Render_Font_Load_Failed,
      Text_Render_Font_Not_Loaded,
      Text_Render_Glyph_Failed);

   --  Glyph geometry and atlas upload data produced for a frame's text.
   --
   --  Carries the primary and overlay glyph quads together with the shared
   --  text-atlas pixels a backend uploads. Defined here so a rendering backend
   --  can consume the result without depending on Files.Rendering.
   --  The most bytes a glyph or icon atlas holds: what the Vulkan backend
   --  uploads, and what Guikit.Text lets its glyph atlas grow to (1024
   --  columns by 4096 rows, one byte each).
   Max_Atlas_Bytes : constant := 4_194_304;

   --  The most bytes of the one atlas a frame of several text sizes uploads:
   --  up to three renderers' glyph atlases side by side.
   Max_Joined_Atlas_Bytes : constant := 3 * Max_Atlas_Bytes;

   --  Where a stacking level of the overlay ends: how many of the overlay's
   --  rectangles, icons (those with Overlay set, in order) and glyphs come
   --  before the next level's.
   --
   --  @field Rectangles Rectangle boundary for this layer.
   --  @field Icons Ordinary icon boundary for this layer.
   --  @field Glyphs Glyph boundary for this layer.
   type Overlay_Level is record
      Rectangles, Icons, Glyphs : Natural := 0;
   end record;
   --  Boundaries separating successive overlay layers.
   package Overlay_Level_Vectors is new Ada.Containers.Vectors (Positive, Overlay_Level);

   --  How one glyph or rectangle of a list is drawn other than plainly.
   --
   --  @field Index Its place in its list.
   --  @field Skew A slant: each point moves right by Skew times its height
   --  above Pivot_Y (a glyph's baseline), so 0.2 is a usual oblique.
   --  @field Pivot_Y The height, in framebuffer pixels, that stays put.
   --  @field Alpha Its opacity, which its colour's is multiplied by.
   --  @field Turned A glyph turned a quarter turn clockwise, as a sideways
   --  letter of vertical text is: its atlas picture drawn so that its top
   --  faces right, filling the command's box, which the caller has made as
   --  wide as the picture is tall and as tall as it is wide. No skew then.
   type Command_Look is record
      Index   : Positive := 1;
      Skew    : Float := 0.0;
      Pivot_Y : Float := 0.0;
      Alpha   : Float range 0.0 .. 1.0 := 1.0;
      Turned  : Boolean := False;
   end record;
   --  Looks in increasing Index; a command not listed is drawn plainly.
   package Command_Look_Vectors is new Ada.Containers.Vectors (Positive, Command_Look);

   --  Positioned text and the atlas data needed to render it.
   --
   --  @field Status Outcome of text generation.
   --  @field Glyphs Positioned body text.
   --  @field Overlay_Glyphs Positioned overlay text.
   --  @field Glyph_Looks How some glyphs are slanted or faded, by index.
   --  @field Overlay_Glyph_Looks How some overlay glyphs are slanted or faded.
   --  @field Rectangle_Looks How some rectangles drawn with this text are faded.
   --  @field Overlay_Rectangle_Looks How some overlay rectangles are faded.
   --  @field Missing_Glyph_Count Characters without an available glyph.
   --  @field Atlas_Width Text texture width in pixels.
   --  @field Atlas_Height Text texture height in pixels.
   --  @field Atlas_Pixels Address of the glyph texture data.
   --  @field Atlas_Bytes Size of the texture payload in bytes.
   --  @field Atlas_Dirty Whether the text texture has changed.
   type Text_Render_Result is record
      Status       : Text_Render_Status := Text_Render_Font_Not_Loaded;
      Glyphs       : Glyph_Command_Vectors.Vector;
      Overlay_Glyphs : Glyph_Command_Vectors.Vector;
      --  The overlay's stacking levels, back to front, each drawn whole
      --  (rectangles, icons, glyphs) before the next: so a higher level's
      --  rectangle covers a lower level's text. What comes after the last
      --  level's ends is one more level. Empty: the overlay is one level.
      Overlay_Levels : Overlay_Level_Vectors.Vector;
      --  How some of the glyphs and overlay glyphs, and of the rectangles
      --  and overlay rectangles drawn with this text, are slanted or
      --  faded: by their index in those lists, in increasing order.
      Glyph_Looks, Overlay_Glyph_Looks : Command_Look_Vectors.Vector;
      Rectangle_Looks, Overlay_Rectangle_Looks : Command_Look_Vectors.Vector;
      --  Codepoints the font draws as pictures rather than outlines: emoji. They
      --  cannot be glyph quads, because those read the alpha atlas, where a
      --  coverage value has no colour to carry. They leave as icons instead and
      --  join the icon pass, which already draws arbitrary RGBA.
      Colour_Icons : Icon_Command_Vectors.Vector;
      Missing_Glyph_Count : Natural := 0;
      Atlas_Width  : Natural := 0;
      Atlas_Height : Natural := 0;
      Atlas_Pixels : System.Address := System.Null_Address;
      Atlas_Bytes  : Natural := 0;
      Atlas_Dirty  : Boolean := False;
      --  The atlas content these glyphs index: it changes whenever glyphs
      --  are packed or the font is reloaded. A renderer uploads the atlas
      --  when this differs from the version it holds, so a result reused
      --  for an unchanged frame uploads nothing, and one a failed present
      --  never uploaded is sent again.
      Atlas_Version : Natural := 0;
   end record;

end Guikit.Draw;
