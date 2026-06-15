using UnityEngine;

[RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
public class ProceduralCubeMetasegment_19 : MonoBehaviour
{
    [Header("Shader & Material")]
    public Shader metaballShader;
    public Material metaballMaterial;

    [Header("Dynamic Span Coordinates")]
    public Vector3 startCoordinate = new Vector3(0f, 0f, 0f);
    public Vector3 endCoordinate = new Vector3(5f, 3f, 5f);

    [Header("Visual Configurations")]
    [ColorUsage(true, true)] public Color metaballColor = new Color(1.0f, 0.6f, 0.0f, 1.0f); 
    [Range(0.01f, 0.5f)] public float baseLineRadius = 0.5f;   // 0.5 makes the cylinder diameter exactly match the box thickness

    [Header("Wireframe Settings")]
    public bool showWireframe = true; 
    [ColorUsage(true, true)] public Color wireframeColor = new Color(1.0f, 1.0f, 1.0f, 0.3f); 
    [Range(0.001f, 0.02f)] public float wireframeThickness = 0.003f;

    private Mesh combinedMetacubeMesh;
    private Matrix4x4[] instancedMatrices;
    private RenderParams renderParams;
    private MaterialPropertyBlock propertyBlock;

    private Vector4[] colorArray;
    private float[] radiusArray;
    private Vector4[] wireColorArray;
    private float[] wireThicknessArray;

    void Start()
    {
        if (metaballMaterial == null && metaballShader != null)
        {
            metaballMaterial = new Material(metaballShader);
        }
        else if (metaballMaterial == null)
        {
            metaballShader = Shader.Find("Custom/ProceduralCubeMetasegment15");
            if (metaballShader != null)
                metaballMaterial = new Material(metaballShader);
        }

        BuildCombinedMetacubeMesh();
        ConfigureRenderParameters();
    }

    void Update()
    {
        BuildInstanceMatricesFromCoordinates();
        
        if (instancedMatrices == null || instancedMatrices.Length == 0 || metaballMaterial == null) 
            return;

        if (showWireframe)
        {
            metaballMaterial.EnableKeyword("SHOW_WIREFRAME");
            metaballMaterial.SetFloat("_ShowWireframe", 1f);
        }
        else
        {
            metaballMaterial.DisableKeyword("SHOW_WIREFRAME");
            metaballMaterial.SetFloat("_ShowWireframe", 0f);
        }

        UpdateMaterialProperties();
        Graphics.RenderMeshInstanced(renderParams, combinedMetacubeMesh, 0, instancedMatrices);
    }

    void BuildCombinedMetacubeMesh()
    {
        float size = 0.5f; 

        Vector3[] vertices = new Vector3[24];
        int[] indices = new int[36];

        // Front Face
        vertices[0] = new Vector3(-size, -size,  size); vertices[1] = new Vector3( size, -size,  size);
        vertices[2] = new Vector3( size,  size,  size); vertices[3] = new Vector3(-size,  size,  size);
        // Back Face
        vertices[4] = new Vector3( size, -size, -size); vertices[5] = new Vector3(-size, -size, -size);
        vertices[6] = new Vector3(-size,  size, -size); vertices[7] = new Vector3( size,  size, -size);
        // Left Face
        vertices[8] = new Vector3(-size, -size, -size); vertices[9] = new Vector3(-size, -size,  size);
        vertices[10] = new Vector3(-size,  size,  size); vertices[11] = new Vector3(-size,  size, -size);
        // Right Face
        vertices[12] = new Vector3( size, -size,  size); vertices[13] = new Vector3( size, -size, -size);
        vertices[14] = new Vector3( size,  size, -size); vertices[15] = new Vector3( size,  size,  size);
        // Top Face
        vertices[16] = new Vector3(-size,  size,  size); vertices[17] = new Vector3( size,  size,  size);
        vertices[18] = new Vector3( size,  size, -size); vertices[19] = new Vector3(-size,  size, -size);
        // Bottom Face
        vertices[20] = new Vector3(-size, -size, -size); vertices[21] = new Vector3( size, -size, -size);
        vertices[22] = new Vector3( size, -size,  size); vertices[23] = new Vector3(-size, -size,  size);

        int triIdx = 0;
        for (int i = 0; i < 24; i += 4)
        {
            indices[triIdx + 0] = i + 0; indices[triIdx + 1] = i + 2; indices[triIdx + 2] = i + 1;
            indices[triIdx + 3] = i + 0; indices[triIdx + 4] = i + 3; indices[triIdx + 5] = i + 2;
            triIdx += 6;
        }

        combinedMetacubeMesh = new Mesh();
        combinedMetacubeMesh.vertices = vertices;
        combinedMetacubeMesh.triangles = indices;
        combinedMetacubeMesh.RecalculateBounds();
    }

    void BuildInstanceMatricesFromCoordinates()
    {
        // We are rendering 1 primary segment spanning between our parameters here
        int count = 1; 

        if (instancedMatrices == null || instancedMatrices.Length != count)
        {
            instancedMatrices = new Matrix4x4[count];
            colorArray = new Vector4[count];
            radiusArray = new float[count];
            wireColorArray = new Vector4[count];
            wireThicknessArray = new float[count];
        }

        // Calculate line segment details
        Vector3 directionVec = endCoordinate - startCoordinate;
        float segmentLength = directionVec.magnitude;

        // Fallback safety to prevent rendering errors if coordinates match exactly
        if (segmentLength < 0.001f)
        {
            segmentLength = 0.001f;
            directionVec = Vector3.right * 0.001f;
        }

        // Midpoint handles position placement
        Vector3 middlePosition = startCoordinate + (directionVec * 0.5f);

        // Find orientation rotation targeting the shader's native alignment axis (Local X)
        Quaternion lookRotation = Quaternion.FromToRotation(Vector3.right, directionVec.normalized);

        // Calculate thickness limits from the user-set radius parameter
        float boxThickness = baseLineRadius * 2f;
        Vector3 instanceScale = new Vector3(segmentLength, boxThickness, boxThickness);

        // Build the precise TRS transformation matrix
        instancedMatrices[0] = Matrix4x4.TRS(middlePosition, lookRotation, instanceScale);
    }

    void ConfigureRenderParameters()
    {
        // Generous bounds setup to encompass dynamic positioning movements
        Bounds cullingBounds = new Bounds(Vector3.zero, new Vector3(1000f, 1000f, 1000f));
        propertyBlock = new MaterialPropertyBlock();

        renderParams = new RenderParams(metaballMaterial)
        {
            receiveShadows = false,
            shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off,
            worldBounds = cullingBounds,
            matProps = propertyBlock
        };
    }

    void UpdateMaterialProperties()
    {
        int count = instancedMatrices.Length;

        for (int i = 0; i < count; i++)
        {
            colorArray[i] = metaballColor;
            radiusArray[i] = 0.5f; 
            wireColorArray[i] = wireframeColor;
            wireThicknessArray[i] = wireframeThickness;
        }

        propertyBlock.SetVectorArray("_Color", colorArray);
        propertyBlock.SetFloatArray("_LineRadius", radiusArray);
        propertyBlock.SetVectorArray("_WireColor", wireColorArray);
        propertyBlock.SetFloatArray("_WireThickness", wireThicknessArray);
    }

    // Optional: Draw helper handles in Scene View to manipulate coordinates easily
    private void OnDrawGizmosSelected()
    {
        Gizmos.color = Color.green;
        Gizmos.DrawSphere(startCoordinate, 0.15f);
        Gizmos.color = Color.red;
        Gizmos.DrawSphere(endCoordinate, 0.15f);
        Gizmos.color = Color.yellow;
        Gizmos.DrawLine(startCoordinate, endCoordinate);
    }
}