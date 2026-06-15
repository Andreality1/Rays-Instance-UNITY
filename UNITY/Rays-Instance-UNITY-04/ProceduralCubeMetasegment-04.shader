Shader "Custom/ProceduralCubeMetasegment-04"


// {
//     Properties
//     {
//         _Color ("Metasegment Color", Color) = (1, 0.6, 0, 1) // Neon Amber
//         _LineRadius ("Segment Radius", Range(0.01, 0.4)) = 0.12
//     }
//     SubShader
//     {
//         Tags { "RenderType"="Opaque" "Queue"="Geometry" }
//         LOD 100

//         Pass
//         {
//             Cull Off // Keeps volume rendering visible from all viewing angles
            
//             CGPROGRAM
//             #pragma vertex vert
//             #pragma fragment frag
//             #include "UnityCG.cginc"

//             struct appdata
//             {
//                 float4 vertex : POSITION; // Receives coordinates passed straight from C# vertex array
//             };

//             struct v2f
//             {
//                 float4 vertex   : SV_POSITION;
//                 float3 localPos : TEXCOORD0; // Direct interpolation of custom vertex positions
//                 float3 viewDir  : TEXCOORD1; // Object space direction of the ray
//             };

//             float4 _Color;
//             float _LineRadius;

//             // Signed Distance Function for a 3D Capsule / Line Segment
//             float sdCapsule(float3 p, float3 a, float3 b, float r)
//             {
//                 float3 pa = p - a, ba = b - a;
//                 float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
//                 return length(pa - ba * h) - r;
//             }

//             // Scene calculation mapping a metasegment inside local custom mesh boundaries
//             float map(float3 p)
//             {
//                 // Define two endpoints (A and B) within our explicit (-0.5 to 0.5) custom mesh bounds.
//                 // We stretch the line horizontally along the local X-axis.
//                 float3 pA = float3(-0.35, 0.0, 0.0);
//                 float3 pB = float3( 0.35, 0.0, 0.0);

//                 // Animate the endpoints dynamically over time so the metasegment twists/deforms fluidly
//                 pA.y += sin(_Time.y * 2.0) * 0.15;
//                 pA.z += cos(_Time.y * 1.5) * 0.15;

//                 pB.y += cos(_Time.y * 2.3) * 0.15;
//                 pB.z += sin(_Time.y * 1.8) * 0.15;

//                 // Calculate the distance to this animated line segment with a custom width/radius
//                 float d = sdCapsule(p, pA, pB, _LineRadius);

//                 return d;
//             }

//             // Normals generation using local space coordinate sampling derivatives
//             float3 getNormal(float3 p)
//             {
//                 float2 e = float2(0.001, 0.0);
//                 return normalize(float3(
//                     map(p + e.xyy) - map(p - e.xyy),
//                     map(p + e.yxy) - map(p - e.yxy),
//                     map(p + e.yyx) - map(p - e.yyx)
//                 ));
//             }

//             v2f vert (appdata v)
//             {
//                 v2f o;
//                 o.vertex = UnityObjectToClipPos(v.vertex);
                
//                 // Directly bind structural raw vertex coordinates to go downstream to fragment stage
//                 o.localPos = v.vertex.xyz; 
                
//                 // Translate the camera position directly into object space coordinates
//                 float3 objectSpaceCameraPos = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
//                 o.viewDir = o.localPos - objectSpaceCameraPos; // Un-normalized to preserve proper ray scale
                
//                 return o;
//             }

//             fixed4 frag (v2f i) : SV_Target
//             {
//                 // Setup the ray using structural raw coordinates
//                 float3 rayOrigin = i.localPos;
//                 float3 rayDir = normalize(i.viewDir);

//                 float t = 0.0;
//                 float maxDistance = 3.0; 
//                 bool hit = false;
//                 float3 p = rayOrigin;

//                 // Raymarch execution inside the custom vertex grid space
//                 for (int step = 0; step < 64; step++)
//                 {
//                     p = rayOrigin + rayDir * t;
                    
//                     // Stop marching if the ray drifts away from the explicit boundary edges (-0.5 to 0.5)
//                     if (any(abs(p) > 0.51)) {
//                         break;
//                     }

//                     float d = map(p);
                    
//                     if (d < 0.001) // Metasegment capsule surface hit
//                     {
//                         hit = true;
//                         break;
//                     }
                    
//                     // Always advance safely forward based on distance field thickness
//                     t += max(d, 0.005); 
//                     if (t > maxDistance) break;
//                 }

//                 if (hit)
//                 {
//                     float3 normal = getNormal(p);
//                     float3 lightDir = normalize(float3(0.5, 1.0, -0.4));
//                     float diffuse = max(0.2, dot(normal, lightDir)); // 0.2 ambient base floor
                    
//                     return _Color * diffuse;
//                 }

//                 // Discard pixels where the ray passes entirely through the bounds without hitting the capsule
//                 discard;
//                 return 0;
//             }
//             ENDCG
//         }
//     }
// }


// {
//     Properties
//     {
//         _Color ("Metasegment Color", Color) = (1, 0.6, 0, 1)
//         _LineRadius ("Segment Radius", Range(0.01, 0.4)) = 0.12
        
//         _WireColor ("Wireframe Color", Color) = (1, 1, 1, 1) // Set default opacity to solid white
//         _WireThickness ("Wireframe Thickness", Range(0.01, 0.1)) = 0.03 // Increased defaults slightly
//     }
//     SubShader
//     {
//         Tags { "RenderType"="Opaque" "Queue"="Geometry+1" }
//         LOD 100

//         // ==========================================
//         // PASS 1: RAYMARCHED METASEGMENT CAPSULE
//         // ==========================================
//         Pass
//         {
//             Cull Off
//             ZWrite On
            
//             CGPROGRAM
//             #pragma vertex vert
//             #pragma fragment frag
//             #include "UnityCG.cginc"

//             struct appdata
//             {
//                 float4 vertex : POSITION;
//             };

//             struct v2f
//             {
//                 float4 vertex   : SV_POSITION;
//                 float3 localPos : TEXCOORD0;
//                 float3 viewDir  : TEXCOORD1;
//             };

//             float4 _Color;
//             float _LineRadius;

//             float sdCapsule(float3 p, float3 a, float3 b, float r)
//             {
//                 float3 pa = p - a, ba = b - a;
//                 float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
//                 return length(pa - ba * h) - r;
//             }

//             float map(float3 p)
//             {
//                 float3 pA = float3(-0.32, 0.0, 0.0);
//                 float3 pB = float3( 0.32, 0.0, 0.0);

//                 pA.y += sin(_Time.y * 2.1) * 0.15;
//                 pA.z += cos(_Time.y * 1.4) * 0.15;

//                 pB.y += cos(_Time.y * 2.4) * 0.15;
//                 pB.z += sin(_Time.y * 1.7) * 0.15;

//                 return sdCapsule(p, pA, pB, _LineRadius);
//             }

//             float3 getNormal(float3 p)
//             {
//                 float2 e = float2(0.001, 0.0);
//                 return normalize(float3(
//                     map(p + e.xyy) - map(p - e.xyy),
//                     map(p + e.yxy) - map(p - e.yxy),
//                     map(p + e.yyx) - map(p - e.yyx)
//                 ));
//             }

//             v2f vert (appdata v)
//             {
//                 v2f o;
//                 o.vertex = UnityObjectToClipPos(v.vertex);
//                 o.localPos = v.vertex.xyz; 
//                 float3 objectSpaceCameraPos = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
//                 o.viewDir = o.localPos - objectSpaceCameraPos;
//                 return o;
//             }

//             fixed4 frag (v2f i) : SV_Target
//             {
//                 float3 rayOrigin = i.localPos;
//                 float3 rayDir = normalize(i.viewDir);

//                 float t = 0.0;
//                 float maxDistance = 3.0; 
//                 bool hit = false;
//                 float3 p = rayOrigin;

//                 for (int step = 0; step < 64; step++)
//                 {
//                     p = rayOrigin + rayDir * t;
//                     if (any(abs(p) > 0.51)) break;

//                     float d = map(p);
//                     if (d < 0.001) 
//                     {
//                         hit = true;
//                         break;
//                     }
//                     t += max(d, 0.005); 
//                     if (t > maxDistance) break;
//                 }

//                 if (hit)
//                 {
//                     float3 normal = getNormal(p);
//                     float3 lightDir = normalize(float3(0.5, 1.0, -0.4));
//                     float diffuse = max(0.2, dot(normal, lightDir));
//                     return _Color * diffuse;
//                 }

//                 discard;
//                 return 0;
//             }
//             ENDCG
//         }

//         // ==========================================
//         // PASS 2: PROCEDURAL TRIANGLE WIREFRAME GRID
//         // ==========================================
//         Pass
//         {
//             Blend SrcAlpha OneMinusSrcAlpha
//             ZWrite Off
//             Cull Off
//             ZTest Always // CRITICAL FIX: Forces wireframe overlay to render above the volume depth

//             CGPROGRAM
//             #pragma target 4.0
//             #pragma vertex vert
//             #pragma geometry geom
//             #pragma fragment frag
//             #include "UnityCG.cginc"

//             struct appdata
//             {
//                 float4 vertex : POSITION;
//             };

//             struct v2g
//             {
//                 float4 vertex : SV_POSITION;
//             };

//             struct g2f
//             {
//                 float4 vertex : SV_POSITION;
//                 float3 barycentric : TEXCOORD0; 
//             };

//             float4 _WireColor;
//             float _WireThickness;

//             v2g vert(appdata v)
//             {
//                 v2g o;
//                 o.vertex = UnityObjectToClipPos(v.vertex);
//                 return o;
//             }

//             [maxvertexcount(3)]
//             void geom(triangle v2g input[3], inout TriangleStream<g2f> triStream)
//             {
//                 g2f o;

//                 o.vertex = input[0].vertex;
//                 o.barycentric = float3(1, 0, 0);
//                 triStream.Append(o);

//                 o.vertex = input[1].vertex;
//                 o.barycentric = float3(0, 1, 0);
//                 triStream.Append(o);

//                 o.vertex = input[2].vertex;
//                 o.barycentric = float3(0, 0, 1);
//                 triStream.Append(o);
//             }

//             fixed4 frag(g2f i) : SV_Target
//             {
//                 // Find shortest distance towards any structural triangle edge edge
//                 float minBary = min(min(i.barycentric.x, i.barycentric.y), i.barycentric.z);
                
//                 // Absolute step threshold to guarantee lines remain visible regardless of resolution
//                 float wireAlpha = step(minBary, _WireThickness);

//                 // Completely eliminate interior face pixels to keep inner volume view clear
//                 if (wireAlpha < 0.01) discard;

//                 return float4(_WireColor.rgb, _WireColor.a * wireAlpha);
//             }
//             ENDCG
//         }
//     }
// }


{
    Properties
    {
        _WireColor ("Wireframe Color", Color) = (1, 1, 1, 1)
        _WireThickness ("Wireframe Thickness", Range(0.001, 0.1)) = 0.02
    }
    SubShader
    {
        // Tagged transparent to cleanly render empty hollow space inside the wireframe
        Tags { "RenderType"="Transparent" "Queue"="Transparent" }
        LOD 100

        Pass
        {
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite Off
            Cull Off
            ZTest LEqual 

            CGPROGRAM
            #pragma target 4.0
            #pragma vertex vert
            #pragma geometry geom
            #pragma fragment frag
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
            };

            struct v2g
            {
                float4 vertex : SV_POSITION;
            };

            struct g2f
            {
                float4 vertex : SV_POSITION;
                float3 barycentric : TEXCOORD0; // Target edge data tracker
            };

            float4 _WireColor;
            float _WireThickness;

            v2g vert(appdata v)
            {
                v2g o;
                o.vertex = UnityObjectToClipPos(v.vertex);
                return o;
            }

            // Geometry processor converts standard primitive stream into explicit triangle arrays
            [maxvertexcount(3)]
            void geom(triangle v2g input[3], inout TriangleStream<g2f> triStream)
            {
                g2f o;

                // Vertex 1
                o.vertex = input[0].vertex;
                o.barycentric = float3(1, 0, 0);
                triStream.Append(o);

                // Vertex 2
                o.vertex = input[1].vertex;
                o.barycentric = float3(0, 1, 0);
                triStream.Append(o);

                // Vertex 3
                o.vertex = input[2].vertex;
                o.barycentric = float3(0, 0, 1);
                triStream.Append(o);
            }

            fixed4 frag(g2f i) : SV_Target
            {
                // Find shortest proximity scaling vector towards any triangle boundary edge lane
                float minBary = min(min(i.barycentric.x, i.barycentric.y), i.barycentric.z);
                
                // Creates a clean binary border boundary line execution structure
                float wireAlpha = step(minBary, _WireThickness);

                // Erase inner face pixels entirely so you can see straight inside the hollow box
                if (wireAlpha < 0.001) discard;

                return float4(_WireColor.rgb, _WireColor.a * wireAlpha);
            }
            ENDCG
        }
    }
}