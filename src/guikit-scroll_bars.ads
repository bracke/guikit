with Guikit.Layout;

package Guikit.Scroll_Bars is
   --  A drawn vertical scrollbar that a pointer presses and drags: where the
   --  last frame put it, and where its thumb is held. A component draws the
   --  bar itself (Guikit.Widgets.Draw_Scrollbar) and keeps one of these.

   --  A scrollbar's place, and the hold on its thumb.
   type Bar is private;

   --  Say where a frame drew the bar. A hold on its thumb goes on.
   --
   --  @param Item The bar.
   --  @param X Left edge in pixels.
   --  @param Y Top edge in pixels.
   --  @param Width Width in pixels.
   --  @param Length The track's length in pixels.
   --  @param Thumb The thumb drawn in it.
   --  @param Page How far a press beside the thumb goes.
   --  @param Furthest The last position.
   procedure Place
     (Item     : in out Bar;
      X        : Natural;
      Y        : Natural;
      Width    : Natural;
      Length   : Natural;
      Thumb    : Guikit.Layout.Scrollbar_Thumb;
      Page     : Natural;
      Furthest : Natural);

   --  Say that a frame drew none, which ends a hold too.
   --
   --  @param Item The bar.
   procedure Remove (Item : in out Bar);

   --  Offer the bar a press: on the thumb it takes hold of it, beside it it
   --  turns a page. Any press ends an earlier hold.
   --
   --  @param Item The bar.
   --  @param X Pointer X in pixels.
   --  @param Y Pointer Y in pixels.
   --  @param Position How far the content is scrolled.
   --  @param Taken Whether the press was on the bar.
   procedure Press
     (Item     : in out Bar;
      X        : Integer;
      Y        : Integer;
      Position : in out Natural;
      Taken    : out Boolean);

   --  Have a held thumb follow the pointer; nothing without a hold.
   --
   --  @param Item The bar.
   --  @param Y Pointer Y in pixels.
   --  @param Position Where the content is scrolled to.
   procedure Drag (Item : Bar; Y : Integer; Position : in out Natural);

private

   --  The place and the hold.
   --
   --  @field Shown Whether the last frame drew it.
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Length The track's length in pixels.
   --  @field Thumb The thumb drawn in it.
   --  @field Page How far a press beside the thumb goes.
   --  @field Furthest The last position.
   --  @field Held Whether the thumb is held.
   --  @field Grip How far below the thumb's top it is held.
   --  @field Travel How far the held thumb can move, as it was taken.
   --  @field Most The last position, as it was taken.
   type Bar is record
      Shown    : Boolean := False;
      X, Y     : Natural := 0;
      Width    : Natural := 0;
      Length   : Natural := 0;
      Thumb    : Guikit.Layout.Scrollbar_Thumb;
      Page     : Natural := 0;
      Furthest : Natural := 0;
      Held     : Boolean := False;
      Grip     : Natural := 0;
      Travel   : Natural := 0;
      Most     : Natural := 0;
   end record;

end Guikit.Scroll_Bars;
