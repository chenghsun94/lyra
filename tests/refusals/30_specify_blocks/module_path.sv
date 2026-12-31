module Child (
    input a,
    output b
);
  assign b = a;
  specify
    specparam tRise = 3;
    (posedge a => (b +: a)) = 3;  // refused: this module path form is not yet supported
  endspecify
endmodule

module Top;
  reg a;
  wire b;
  Child child (a, b);
endmodule
