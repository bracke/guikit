with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

with Guikit.Draw;
with Guikit.List_Panel;

package Guikit.Tree_Panel is
   --  Reusable tree-aware list panel: shared list geometry plus optional
   --  indentation-guide rendering for hierarchical rows.

   --  A list entry together with its indentation depth.
   --
   --  @field Row Content and state of the visible entry.
   --  @field Depth Indentation level within the tree.
   type Tree_Panel_Row is record
      Row   : Guikit.List_Panel.List_Panel_Row;
      Depth : Natural := 0;
   end record;

   --  Flattened tree nodes in display order.
   package Tree_Panel_Row_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Tree_Panel_Row);

   --  Tree heading, indentation and row presentation options.
   --
   --  @field Title Panel heading.
   --  @field Empty_State Message for an empty tree.
   --  @field Line_Height Text line height in pixels.
   --  @field Show_Alternate_Rows Whether to stripe alternate rows.
   --  @field Indent_In_Columns Display columns per depth level.
   --  @field Show_Indent_Guides Whether to draw vertical hierarchy guides.
   type Tree_Panel_Configuration is record
      Title               : Guikit.Draw.UString;
      Empty_State         : Guikit.Draw.UString;
      Line_Height         : Positive := 20;
      Show_Alternate_Rows : Boolean := True;
      Indent_In_Columns   : Natural := 2;
      Show_Indent_Guides  : Boolean := False;
   end record;

   --  Draw a reusable tree panel into the supplied draw vectors.
   --
   --  The caller supplies the rows and controls whether the shared list chrome
   --  is drawn. This package paints the shared list geometry via
   --  Guikit.List_Panel and, when enabled, overlays indentation guides for the
   --  visible tree depth.
   --
   --  @param Rectangles Rectangle draw commands to append to.
   --  @param Text Text draw commands to append to.
   --  @param Accessibility Accessibility nodes to append to.
   --  @param Clip_Width Width of the clip area in pixels.
   --  @param Clip_Height Height of the clip area in pixels.
   --  @param Region_X Left edge of the panel region.
   --  @param Region_Y Top edge of the panel region.
   --  @param Region_Width Width of the panel region.
   --  @param Region_Height Height of the panel region.
   --  @param Config List options plus indentation and guide settings.
   --  @param Rows Rows to draw, each with its tree depth.
   --  @param Draw_Chrome Whether to draw the shared list chrome.
   procedure Draw_Frame
     (Rectangles   : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text         : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility : in out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Clip_Width   : Natural;
      Clip_Height  : Natural;
      Region_X     : Natural;
      Region_Y     : Natural;
      Region_Width : Natural;
      Region_Height : Natural;
      Config       : Tree_Panel_Configuration;
      Rows         : Tree_Panel_Row_Vectors.Vector;
      Draw_Chrome  : Boolean := True);

end Guikit.Tree_Panel;
